# CozyMoon

A cozy, playful period, stress-relief and pro-aging companion for women. It
feels like a close friend: you can confide anything, play brain-free games,
and learn about your body a few tiny steps at a time.

Built with **Flutter** (Android first, iPhone later) and **Firebase**.

## Pilot progress

| Week | What | Status |
| --- | --- | --- |
| 1 | Onboarding, Home, AI friend chat | ✅ done |
| 2 | The Tea Table (anonymous Q&A with a private first answer) | ✅ done |
| 3 | Cozy Nook (games, stories, calm videos, soft sounds) | ✅ done |
| 4 | Learning Hub (3 gentle steps a day), closed test on Google Play | ✅ app done, store steps in [docs/play-store.md](docs/play-store.md) |
| + | Period tracker and forecast (Cycle tab) | ✅ done |
| + | Patterns, perimenopause mode, health flags, doctor summary, phase self-care | ✅ done |

## What works now

- **Onboarding:** three skippable questions (nickname or nameless, friend vibe,
  how you feel, last period date). "Skip, let's just chat" goes straight home.
- **Home:** greeting from the companion, cycle day with *Cozy Cocoon Mode* or
  *Main Character Energy*, quick mood chips, chat starters, day and night themes.
- **Friend chat:** replies match the chosen vibe and cycle phase. *Burn After
  Venting* keeps a chat in memory only and wipes it when turned off or when you
  leave. A safety check shows a calm help banner with helplines for crisis words,
  even offline. If the AI is not reachable, the friend answers warmly instead of
  showing an error. There is a daily cap of 20 AI replies per user.
- **The Tea Table:** anonymous board with topic filters and 8 warm starter
  posts. Every post and reply gets a new random alias (no profiles, no DMs).
  When she writes, she first gets a private *Just for you* answer from the
  friend plus 1 to 2 helpful replies from similar posts, then chooses
  *Keep it private* or *Share anonymously*. Posts and replies are checked for
  personal details (emails, phones, handles, links) and unkindness, and crisis
  posts are kept private with the help banner instead of being published.
  Send Hug works once per post or reply. Without Firebase the table runs on
  the phone only; with Firebase everyone shares one table through the
  `teaFeed`, `teaFirstAnswer`, `teaPublish`, `teaReply` and `teaHug` functions,
  which also run an AI kindness check and never store who wrote what.
- **Cozy Nook:** a *Mystery Comfort Envelope* that picks a story, game or
  tiny calming activity for you. Two no-timer, no-losing games: *Smash
  Annoyance Rocks* (type an annoyance, tap pastel rocks into sparkles with a
  soft pop and a little buzz) and the *Breathing Tea Lantern* (hold it: 4 s in,
  6 s out). Six 2 to 4 minute stories plus *Write me a 2-min cozy story*
  (pick a setting and a vibe; uses the `cozyStory` function, or a library story
  offline). A no-doomscroll video corner that plays inside the app with
  YouTube's privacy-enhanced player. A sound mixer (rain, warm piano pad,
  fireplace) whose sounds are generated in code, with a mini player that stays
  above the tabs.
- **Learning Hub:** *Today's 3 Gentle Steps*, never more than 3: a 60-second
  quiz with a fun explanation, one big idea, and a tiny solo action (a
  5-minute snack plus a 2-minute pajama stretch). Three days of lessons (bone
  and muscle banking, luteal cravings, sleep through your cycle). A new day
  unlocks each calendar day, *Preview tomorrow* lets her peek ahead, and
  earlier days stay open to revisit.
- **Cycle tab (period tracker):** a month calendar to log flow, pain (0 to
  10), mood, symptoms (including midlife ones like hot flashes, night sweats,
  brain fog) and a private note. Quick buttons: *My period started today*,
  *Log past dates*, *How I feel today*. The forecast averages the last 6
  cycles, weighting recent ones most, ignores a likely skipped period, and
  shows a date range with a confidence label (*Rough guess*, *Fairly
  confident*, *Confident*), plus an optional fertile-window estimate (never
  birth control). A life-stage setting (regular, perimenopause, menopause,
  not sure) widens the range and changes the wording. Gentle doctor notes
  appear for irregular cycles, very short or long cycles, 3 months without a
  period, bleeding over 8 days, very heavy flow, strong pain, spotting
  between periods, and (marked urgent) any bleeding after menopause.
  Reminders, each switchable: period coming soon, a daily log nudge, and
  checkups and screenings with her own due dates (yearly checkup, pelvic
  exam, Pap/HPV, mammogram, bone density, colon, skin, dentist, eyes).
  Notifications use discreet wording by default. Export a doctor summary or
  all logs as CSV (copy or email), or delete everything in one tap.
  Logic: `lib/cycle/forecast.dart`, tests in `test/forecast_test.dart`.
- **My Patterns (from the Cycle tab):** cozy self-care ideas for today's
  phase (iron-rich food, heat pad, gentle yoga, early nights, calm videos in
  the Cozy Nook); symptom and mood patterns tied to her real cycles ("low
  mood tends to show up about 3 days before your period"); a month-by-month
  trend chart; **perimenopause mode** (cycle length drift, skipped periods,
  hot flash, sleep and mood trends, and "what's normal at this stage" tips
  based on STRAW+10); soft doctor prompts for very heavy flow, long or
  frequent cycles, strong pain and bleeding between periods; and a
  doctor-visit summary to share as a PDF or copy as text. All worked out on
  the phone and never diagnostic. Logic: `lib/insights/`, tests in
  `test/insights_test.dart`.
- **Privacy:** profile, check-ins, cycle logs and saved chat stay on the phone.
  Cycle logs can optionally be backed up to the user's own private Firestore
  space (`users/{uid}/cycleDays`, anonymous sign-in, rules allow only that
  account); turning backup off deletes the cloud copy.

## Try it without publishing

See [docs/install-on-phone.md](docs/install-on-phone.md): a web preview link,
and an Android test app you can install straight from GitHub. Both are rebuilt
automatically by `.github/workflows/test-builds.yml` whenever `main` changes.

## Run it

1. Install Flutter (3.27 or newer) and Android Studio.
2. `flutter pub get`
3. `flutter run` with an Android phone or emulator connected.

The app runs without Firebase: the friend then uses offline replies.

## Turn on the real AI friend (Firebase + Gemini)

1. Create a Firebase project at https://console.firebase.google.com and add an
   Android app with package name `app.cozymoon.cozymoon`.
2. Download `google-services.json` into `android/app/` (it is git-ignored), and
   add the Google services Gradle plugin as the Firebase console shows.
3. Upgrade the project to the Blaze plan (Cloud Functions need it; the free
   allowance covers a small pilot).
4. Get a Gemini API key from https://aistudio.google.com/apikey and store it:
   `firebase functions:secrets:set GEMINI_API_KEY`
5. Turn on Firestore in the Firebase console (production mode).
6. For the optional private cycle backup, turn on **Anonymous** sign-in under
   Authentication > Sign-in method.
7. Deploy the functions and the locked-down Firestore rules:
   `cd functions && npm install && cd .. && firebase deploy --only functions,firestore:rules`

## Choosing the calm videos

Edit `lib/content/videos.dart` and paste a YouTube video id into each slot
(the part after `watch?v=`). Until a slot has an id, tapping it opens a
YouTube search instead.

## Tests

- App: `flutter test`
- Cloud Function helpers: `cd functions && npm test`

## Not medical advice

CozyMoon is a wellness companion. It does not diagnose or treat anything.
