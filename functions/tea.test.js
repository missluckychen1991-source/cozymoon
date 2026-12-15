const test = require('node:test');
const assert = require('node:assert');
const tea = require('./tea');
const seed = require('./seed_posts.json');

test('alias looks cute and random', () => {
  assert.match(tea.alias(), /^[A-Z][a-z]+ [A-Z][a-z]+ #\d{2}$/);
});

test('quick check blocks personal info and unkindness', () => {
  assert.match(tea.quickCheck('email me at a@b.com'), /email/);
  assert.match(tea.quickCheck('call 0912 345 678'), /phone/);
  assert.match(tea.quickCheck('you are so stupid'), /hurtful/);
  assert.strictEqual(tea.quickCheck('Day 2 cramps are brutal, any tips?'), null);
});

test('moderation fails closed on bad output', () => {
  assert.deepStrictEqual(tea.parseModeration('{"allow":true,"crisis":false}'), { allow: true, crisis: false, reason: null });
  assert.strictEqual(tea.parseModeration('nonsense').allow, false);
  assert.strictEqual(tea.parseModeration('{"allow":true,"crisis":true}').allow, false);
});

test('seed has 13 posts with 2-3 replies and unique ids', () => {
  assert.strictEqual(seed.length, 13);
  assert.strictEqual(new Set(seed.map((p) => p.id)).size, seed.length);
  assert.ok(seed.some((p) => p.tag === 'perimenopause'));
  for (const p of seed) {
    assert.ok(p.replies.length >= 2 && p.replies.length <= 3);
    assert.ok(tea.TAGS.includes(p.tag));
  }
});

test('client post shape', () => {
  const p = tea.toClientPost('id1', { alias: 'A', tag: 'solo', text: 't', createdAt: new Date(0), replies: [] });
  assert.strictEqual(p.createdAt, '1970-01-01T00:00:00.000Z');
  assert.strictEqual(p.hugs, 0);
});

test('only missing seeds are added, with stable reply ids', () => {
  const missing = tea.missingSeeds(['seed1', 'seed2', 'seed3', 'seed4', 'seed5', 'seed6', 'seed7', 'seed8'], seed);
  assert.deepStrictEqual(missing.map((p) => p.id), ['seed9', 'seed10', 'seed11', 'seed12', 'seed13']);
  assert.strictEqual(tea.missingSeeds(seed.map((p) => p.id), seed).length, 0);
  const doc = tea.seedDoc(seed[0], 10 * 3600e3, (ms) => ms);
  assert.strictEqual(doc.createdAt, (10 - seed[0].hoursAgo) * 3600e3);
  assert.strictEqual(doc.replies[0].id, 'seed1-r0');
  assert.ok(doc.replies[0].createdAt > doc.createdAt);
});
