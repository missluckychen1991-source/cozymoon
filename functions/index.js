// Cloud Function that lets the app talk to Gemini without shipping the API
// key inside the app. Deploy with: firebase deploy --only functions
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret } = require('firebase-functions/params');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, FieldValue, Timestamp } = require('firebase-admin/firestore');
const { needsCrisisSupport, needsUrgentCare, URGENT_TEXT, systemPrompt, toGeminiContents } = require('./friend');
const tea = require('./tea');
const { generate } = require('./gemini');
const seedPosts = require('./seed_posts.json');

initializeApp();
const db = getFirestore();
const GEMINI_API_KEY = defineSecret('GEMINI_API_KEY');
const opts = { secrets: [GEMINI_API_KEY], region: 'us-central1', maxInstances: 10 };

exports.friendChat = onCall(
  opts,
  async (request) => {
    const data = request.data || {};
    const message = typeof data.message === 'string' ? data.message.trim() : '';
    if (!message) throw new HttpsError('invalid-argument', 'message is required');

    if (needsCrisisSupport(message)) {
      return {
        crisis: true,
        text:
          "I'm really glad you told me. You deserve real support right now, more than I can give as an app. " +
          "Please reach out to someone who can be with you. I'm still here, and we can keep talking.",
      };
    }

    if (needsUrgentCare(message)) return { crisis: false, text: URGENT_TEXT };

    let text;
    try {
      text = await generate(GEMINI_API_KEY.value(), {
        system: systemPrompt(data),
        contents: toGeminiContents(data.history, message),
      });
    } catch (e) {
      throw new HttpsError('unavailable', e.message);
    }
    return { crisis: false, text };
  },
);

// ---------------- The Tea Table ----------------
// Posts live in the "teaPosts" collection. Nothing links a post to a person:
// no user id, device id or IP is stored, and every post and reply gets a new
// random alias. Only these functions write to Firestore (deny all client
// access in firestore.rules).

const posts = () => db.collection('teaPosts');
const CRISIS_TEXT =
  "This sounds really heavy, so I've kept it private. You deserve support from a real person right now. " +
  'Please reach out to a crisis line or your local emergency number.';

let seeded = false;

/** Adds any starter posts the table doesn't have yet (once per instance). */
async function seedMissing() {
  if (seeded) return;
  const refs = seedPosts.map((p) => posts().doc(p.id));
  const snaps = await db.getAll(...refs);
  const missing = tea.missingSeeds(snaps.filter((s) => s.exists).map((s) => s.id), seedPosts);
  if (missing.length) {
    const batch = db.batch();
    const now = Date.now();
    for (const p of missing) batch.set(posts().doc(p.id), tea.seedDoc(p, now, Timestamp.fromMillis));
    await batch.commit();
  }
  seeded = true;
}

/** Rules first, then the AI check. Returns {ok} or {ok:false, reason, crisis}. */
async function moderate(text) {
  if (needsCrisisSupport(text)) return { ok: false, crisis: true, reason: CRISIS_TEXT };
  const quick = tea.quickCheck(text);
  if (quick) return { ok: false, crisis: false, reason: quick };
  let verdict;
  try {
    const raw = await generate(GEMINI_API_KEY.value(), {
      system: tea.MODERATION_PROMPT,
      contents: [{ role: 'user', parts: [{ text }] }],
      temperature: 0,
      maxOutputTokens: 120,
      json: true,
    });
    verdict = tea.parseModeration(raw);
  } catch (_) {
    verdict = tea.parseModeration('');
  }
  if (verdict.crisis) return { ok: false, crisis: true, reason: CRISIS_TEXT };
  if (!verdict.allow) {
    return { ok: false, crisis: false, reason: verdict.reason || 'This might land as hurtful. Could you soften it?' };
  }
  return { ok: true };
}

exports.teaFeed = onCall(opts, async () => {
  await seedMissing();
  const snap = await posts().orderBy('createdAt', 'desc').limit(100).get();
  return { posts: snap.docs.filter((d) => !d.get('hidden')).map((d) => tea.toClientPost(d.id, d.data())) };
});

exports.teaFirstAnswer = onCall(opts, async (request) => {
  const data = request.data || {};
  const text = typeof data.text === 'string' ? data.text.trim().slice(0, 1000) : '';
  if (!text) throw new HttpsError('invalid-argument', 'text is required');
  if (needsCrisisSupport(text)) return { crisis: true, text: CRISIS_TEXT };
  if (needsUrgentCare(text)) return { crisis: false, text: URGENT_TEXT };
  try {
    const answer = await generate(GEMINI_API_KEY.value(), {
      system: tea.firstAnswerPrompt(data),
      contents: [{ role: 'user', parts: [{ text }] }],
    });
    return { crisis: false, text: answer };
  } catch (e) {
    throw new HttpsError('unavailable', e.message);
  }
});

exports.teaPublish = onCall(opts, async (request) => {
  const data = request.data || {};
  const text = typeof data.text === 'string' ? data.text.trim() : '';
  const tag = tea.TAGS.includes(data.tag) ? data.tag : 'venting';
  const verdict = await moderate(text);
  if (!verdict.ok) return verdict;
  const doc = { alias: tea.alias(), tag, text, hugs: 0, replies: [], createdAt: Timestamp.now() };
  const ref = await posts().add(doc);
  return { ok: true, post: tea.toClientPost(ref.id, doc) };
});

exports.teaReply = onCall(opts, async (request) => {
  const data = request.data || {};
  const text = typeof data.text === 'string' ? data.text.trim() : '';
  if (typeof data.postId !== 'string') throw new HttpsError('invalid-argument', 'postId is required');
  const verdict = await moderate(text);
  if (!verdict.ok) return verdict;
  const reply = { id: `${data.postId}-r${Date.now()}`, alias: tea.alias(), text, hugs: 0, createdAt: Timestamp.now() };
  await posts().doc(data.postId).update({ replies: FieldValue.arrayUnion(reply) });
  return { ok: true, reply: tea.toClientPost('x', { replies: [reply] }).replies[0] };
});

exports.teaHug = onCall(opts, async (request) => {
  const { postId, replyId } = request.data || {};
  if (typeof postId !== 'string') throw new HttpsError('invalid-argument', 'postId is required');
  const ref = posts().doc(postId);
  if (!replyId) {
    await ref.update({ hugs: FieldValue.increment(1) });
    return { ok: true };
  }
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return;
    const replies = (snap.get('replies') || []).map((r) => (r.id === replyId ? { ...r, hugs: (r.hugs || 0) + 1 } : r));
    tx.update(ref, { replies });
  });
  return { ok: true };
});

// ---------------- Cozy Nook: 2-minute stories ----------------
const STORY_SETTINGS = ['Rainy Café', 'Night Train', 'Seaside Town', 'Bookshop', 'Mountain Cabin', 'Kyoto Garden'];
const STORY_VIBES = ['Sweet Romance', 'Cozy Friendship', 'Funny Mishap', 'Sleepy & Slow', 'Solo Adventure'];

exports.cozyStory = onCall(opts, async (request) => {
  const data = request.data || {};
  const setting = STORY_SETTINGS.includes(data.setting) ? data.setting : 'Rainy Café';
  const vibe = STORY_VIBES.includes(data.vibe) ? data.vibe : 'Cozy Friendship';
  const system = [
    'You write short, comforting stories for tired women who need a little escape.',
    'Write about 280 words. Warm, gentle, a little witty. Second person or third person.',
    'No violence, no toxic drama, no explicit content, no pregnancy or babies.',
    'Any romance is sweet and slow. A happy or hopeful ending.',
    'Reply as JSON: {"title": "<short title>", "body": "<story with paragraphs separated by blank lines>"}.',
  ].join('\n');
  try {
    const raw = await generate(GEMINI_API_KEY.value(), {
      system,
      contents: [{ role: 'user', parts: [{ text: `Setting: ${setting}. Vibe: ${vibe}.` }] }],
      maxOutputTokens: 900,
      json: true,
    });
    const story = JSON.parse(raw.replace(/^```(json)?|```$/g, '').trim());
    return { title: String(story.title || ''), body: String(story.body || '') };
  } catch (e) {
    throw new HttpsError('unavailable', e.message);
  }
});
