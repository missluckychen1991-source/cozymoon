// Learning Hub content: 3 gentle steps a day, never more.
// Everything here is general wellness information, not medical advice.

class QuizStep {
  const QuizStep(
      {required this.question,
      required this.options,
      required this.answer,
      required this.explain});
  final String question;
  final List<String> options;
  final int answer;
  final String explain;
}

class ConceptStep {
  const ConceptStep(
      {required this.title, required this.points, required this.whyItMatters});
  final String title;
  final List<String> points;
  final String whyItMatters;
}

class ActionStep {
  const ActionStep({
    required this.snackTitle,
    required this.snack,
    required this.stretchTitle,
    required this.stretch,
  });
  final String snackTitle;
  final List<String> snack;
  final String stretchTitle;
  final List<String> stretch;
}

class LessonDay {
  const LessonDay(
      {required this.theme,
      required this.emoji,
      required this.quiz,
      required this.concept,
      required this.action,
      this.sources = const []});
  final String theme;
  final String emoji;
  final QuizStep quiz;
  final ConceptStep concept;
  final ActionStep action;

  /// Where the facts come from, shown under the big idea. Names only, no links,
  /// so the lesson works offline and never sends her anywhere unexpected.
  final List<String> sources;
}

/// Shown on every lesson that talks about health after 40.
const healthDisclaimer =
    'General information to help you feel informed, not a diagnosis or a '
    'treatment plan. Your doctor knows your story, so bring questions to them.';

const lessonDays = <LessonDay>[
  LessonDay(
    theme: 'Bone & Muscle Banking',
    emoji: '🦴',
    quiz: QuizStep(
      question: 'Around what age do most women reach their peak bone mass?',
      options: ['Around 18', 'Around 30', 'Around 45'],
      answer: 1,
      explain:
          'Bone mass peaks around your late 20s to early 30s. After that the goal is keeping what '
          'you have, and the habits you build now really do help.',
    ),
    concept: ConceptStep(
      title: 'Your 30s and 40s are a savings account',
      points: [
        'Muscle slowly starts to decline from your 30s if you don\'t use it. Strength work reverses a lot of that, at any age.',
        'Bones respond to load. Lifting, stairs, brisk walks and little hops tell them to stay strong.',
        'Two short strength sessions a week is a great start. Bodyweight counts.',
        'Protein at each meal, plus calcium and vitamin D, give your body the building blocks.',
      ],
      whyItMatters:
          'Strong muscles and bones mean carrying your own groceries, travelling solo and '
          'feeling capable for decades. That\'s leveling up, not slowing down.',
    ),
    action: ActionStep(
      snackTitle: '5-minute strong-bones yogurt bowl',
      snack: [
        'A big scoop of Greek yogurt (or a fortified plant yogurt)',
        'A handful of almonds or walnuts',
        'Berries or a sliced banana',
        'A drizzle of honey if you like',
      ],
      stretchTitle: '2-minute pajama strength',
      stretch: [
        'Stand in front of a chair. Sit down slowly, stand back up. 10 times.',
        'Hold the back of the chair and rise onto your toes, then lower. 10 times.',
        'Shake out your arms and legs. Done!',
      ],
    ),
  ),
  LessonDay(
    theme: 'Decoding Luteal Cravings',
    emoji: '🍫',
    quiz: QuizStep(
      question:
          'Why do many women crave more food in the week or two before their period?',
      options: [
        'It\'s a lack of willpower',
        'Hormone shifts, and the body uses a little more energy',
        'It\'s all in your head',
      ],
      answer: 1,
      explain:
          'After ovulation, progesterone rises and your resting energy use can go up a little. Mood '
          'chemicals like serotonin can dip too, which makes carbs extra tempting. Your body isn\'t '
          'failing, it\'s asking.',
    ),
    concept: ConceptStep(
      title: 'Cravings are messages, not crimes',
      points: [
        'The luteal phase is the stretch between ovulation and your period, usually about 2 weeks.',
        'Pairing carbs with protein or fat (toast with peanut butter, oats with nuts) keeps energy steadier.',
        'Magnesium-rich foods like dark chocolate, nuts, seeds and leafy greens are good friends this week.',
        'Regular meals help. Long gaps make cravings louder.',
      ],
      whyItMatters:
          'When you know why it happens, you can plan for it and drop the guilt. A planned '
          'treat feels much better than a 1 a.m. raid.',
    ),
    action: ActionStep(
      snackTitle: 'Warm cocoa-banana oats',
      snack: [
        'Half a cup of oats cooked with milk or water',
        'Stir in 1 teaspoon of cocoa powder',
        'Top with sliced banana and a spoon of nut butter',
        'Pinch of cinnamon on top',
      ],
      stretchTitle: '2-minute legs up the wall',
      stretch: [
        'Lie on your back with your bottom close to a wall.',
        'Swing your legs up so they rest on the wall. Arms relaxed by your sides.',
        'Breathe slowly into your belly for 2 minutes. Lovely for crampy, puffy days.',
      ],
    ),
  ),
  LessonDay(
    theme: 'Sleep Through Your Cycle',
    emoji: '😴',
    quiz: QuizStep(
      question: 'Which of these can make sleep worse just before your period?',
      options: [
        'Your body temperature runs slightly higher',
        'You\'re secretly a night owl that week',
        'Your pillow is too soft',
      ],
      answer: 0,
      explain:
          'After ovulation, progesterone nudges your core temperature up a little. A warmer body '
          'finds it harder to fall and stay asleep, so a cooler room really helps.',
    ),
    concept: ConceptStep(
      title: 'Your sleep has seasons too',
      points: [
        'Many women sleep lighter in the days before their period and during the first days of bleeding.',
        'From the late 30s and 40s, changing hormones can bring night sweats or 3 a.m. wake-ups. Very common, and worth mentioning to a doctor if it bothers you.',
        'Keep the bedroom cool, dark and quiet. Breathable sheets are worth it.',
        'A steady wake-up time, morning daylight and less late-night alcohol all make sleep deeper.',
      ],
      whyItMatters:
          'Good sleep softens cramps, cravings and mood swings. Protecting it is one of the '
          'kindest things you can do for future you.',
    ),
    action: ActionStep(
      snackTitle: 'Sleepy-time tea and toast',
      snack: [
        'A cup of chamomile or another caffeine-free herbal tea',
        'Half a slice of wholegrain toast with a little nut butter',
        'Have it about an hour before bed, away from screens if you can',
      ],
      stretchTitle: '2-minute bedtime unwind',
      stretch: [
        'Lie on your back and hug your knees to your chest. Rock gently side to side for 30 seconds.',
        'Drop both knees to the right, arms out wide, head to the left. Breathe for 30 seconds. Switch sides.',
        'Finish with 3 slow breaths, longer out than in.',
      ],
    ),
  ),
  LessonDay(
    theme: 'Bones After 40',
    emoji: '🦴',
    quiz: QuizStep(
      question: 'When does bone loss usually speed up the most for women?',
      options: [
        'In the late 20s',
        'In the years around menopause',
        'Only after age 80',
      ],
      answer: 1,
      explain:
          'Estrogen helps protect bone. As it drops around menopause, bone loss speeds up for '
          'several years. That\'s exactly why your 40s are such a good time to give bones '
          'some extra love.',
    ),
    concept: ConceptStep(
      title: 'Bones are alive, and they listen',
      points: [
        'Bone is constantly rebuilt. Weight-bearing movement (walking, stairs, dancing) and strength work tell it to stay dense.',
        'Calcium matters: around 1,000 mg a day for adult women, rising to about 1,200 mg from age 51. Food first: dairy or fortified plant milks, tofu set with calcium, sardines, leafy greens.',
        'Vitamin D helps you absorb calcium. Ask your doctor whether you need a test or a supplement, since needs vary a lot.',
        'Smoking and heavy drinking quietly weaken bones. Good balance and strong legs prevent the falls that break them.',
        'A bone density scan is usually offered at 65, or earlier if you have risk factors like an early menopause or a family history. Worth asking about.',
      ],
      whyItMatters:
          'Strong bones are what keep you hiking, travelling and lifting your own suitcase '
          'into the overhead bin for decades. Every brisk walk is a deposit.',
    ),
    action: ActionStep(
      snackTitle: 'Calcium-friendly snack plate',
      snack: [
        'A few cubes of cheese or a pot of fortified plant yogurt',
        'A handful of almonds',
        'A couple of dried figs or an orange',
        'Glass of milk or fortified oat milk on the side if you like',
      ],
      stretchTitle: '2-minute balance and bounce',
      stretch: [
        'Hold a counter and stand on one foot for 20 seconds. Switch. Twice each side.',
        'Do 10 slow heel raises, then 10 gentle marching steps on the spot.',
        'If your joints and doctor say yes, add 10 tiny hops. Bones love a little impact.',
      ],
    ),
    sources: [
      'NIH Office of Dietary Supplements (calcium and vitamin D)',
      'Bone Health & Osteoporosis Foundation',
      'US Preventive Services Task Force (osteoporosis screening)',
    ],
  ),
  LessonDay(
    theme: 'Your Heart After 40',
    emoji: '❤️',
    quiz: QuizStep(
      question: 'What is the leading cause of death for women in the US?',
      options: ['Breast cancer', 'Heart disease', 'Car accidents'],
      answer: 1,
      explain:
          'Heart disease, by a long way, and many women don\'t know it. The good news: most of '
          'it is linked to things you can track and change, so knowing your numbers is power.',
    ),
    concept: ConceptStep(
      title: 'Meet your heart\'s new season',
      points: [
        'Estrogen gives some heart protection. Around menopause, LDL ("lousy") cholesterol and blood pressure often creep up, even if nothing else changed.',
        'Know your numbers: blood pressure, cholesterol and blood sugar. A yearly checkup is the easy way to keep an eye on them.',
        'The big helpers are simple: about 150 minutes of moderate movement a week, plants and whole grains, good sleep, not smoking.',
        'Women\'s heart attack signs can be quieter: shortness of breath, nausea, unusual tiredness, or pain in the jaw, neck, back or arm, with or without chest pain.',
        'If you notice those signs, call your local emergency number right away. Don\'t wait it out and don\'t drive yourself.',
      ],
      whyItMatters:
          'Your heart is the engine of every solo trip, late-night dance and slow Sunday walk. '
          'Looking after it now is one of the most generous things you can do for older you.',
    ),
    action: ActionStep(
      snackTitle: 'Heart-happy toast',
      snack: [
        'A slice of wholegrain toast',
        'Mashed avocado or a spread of hummus',
        'Cherry tomatoes and a sprinkle of seeds',
        'A squeeze of lemon instead of extra salt',
      ],
      stretchTitle: '2-minute heart warm-up',
      stretch: [
        'March on the spot for 30 seconds, swinging your arms.',
        'Step side to side with a little clap for 30 seconds.',
        'Roll your shoulders back 10 times, then take 3 slow, deep breaths.',
      ],
    ),
    sources: [
      'American Heart Association (Life\'s Essential 8, menopause and heart health)',
      'US Centers for Disease Control and Prevention (women and heart disease)',
    ],
  ),
  LessonDay(
    theme: 'Hormones After 40',
    emoji: '🌗',
    quiz: QuizStep(
      question: 'When is menopause officially reached?',
      options: [
        'The first time a period is skipped',
        'After 12 months in a row with no period',
        'On your 50th birthday',
      ],
      answer: 1,
      explain:
          'Menopause is one day: the point when you\'ve gone 12 months in a row without a period. '
          'The years of change before it are called perimenopause, and they can start in your 40s, '
          'sometimes earlier.',
    ),
    concept: ConceptStep(
      title: 'Perimenopause is a rollercoaster, not a light switch',
      points: [
        'Hormones don\'t just drop, they swing. Estrogen can spike and dip, which explains a lot of the "why is this happening" moments.',
        'Common signs: cycles getting shorter, longer or unpredictable, heavier or lighter flow, hot flashes, night sweats, poorer sleep, mood swings, brain fog, vaginal dryness.',
        'It often begins in the mid-40s and lasts around 4 years on average, though it can be shorter or much longer. The average age of menopause is about 51.',
        'Pregnancy is still possible in perimenopause. If you want to stay childfree, keep using contraception until your doctor says you can stop.',
        'There are real options for symptoms, from lifestyle changes to hormone therapy and non-hormonal medicines. A doctor can talk you through what fits you.',
        'Very heavy bleeding, bleeding between periods, or any bleeding after menopause is worth getting checked.',
      ],
      whyItMatters:
          'Knowing what\'s normal turns "am I falling apart?" into "ah, it\'s hormones, and I '
          'have options." You deserve to feel like yourself through this, not just put up with it.',
    ),
    action: ActionStep(
      snackTitle: 'Cool-down evening plate',
      snack: [
        'A bowl of edamame or a small tofu stir-fry',
        'Brown rice or a slice of wholegrain bread',
        'A big glass of cool water, and go easy on spicy food and alcohol tonight if hot flashes bother you',
      ],
      stretchTitle: '2-minute cooling breath',
      stretch: [
        'Sit comfortably and drop your shoulders.',
        'Breathe in through your nose for 4, out slowly through your mouth for 6. Repeat 6 times.',
        'Finish by pressing a cool cloth to the back of your neck. Lovely during a flash.',
      ],
    ),
    sources: [
      'US Office on Women\'s Health (menopause basics)',
      'The Menopause Society',
      'NHS (perimenopause and menopause)',
    ],
  ),
];
