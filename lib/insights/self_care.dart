import '../models/cycle.dart' show Phase;

/// Cozy, non-medical self-care ideas for each part of her cycle.

enum SelfCareAction { none, calmVideos }

class SelfCareIdea {
  const SelfCareIdea(this.id, this.emoji, this.title, this.body,
      {this.action = SelfCareAction.none});
  final String id;
  final String emoji;
  final String title;
  final String body;
  final SelfCareAction action;
}

const _calmVideos = SelfCareIdea(
  'calm-videos',
  '📺',
  'A calm video break',
  'Ten minutes of pottery, rain or otters in the Cozy Nook. No doomscrolling.',
  action: SelfCareAction.calmVideos,
);

const selfCareByPhase = <Phase, List<SelfCareIdea>>{
  Phase.menstrual: [
    SelfCareIdea(
        'iron-foods',
        '🥬',
        'Iron-rich comfort food',
        'Lentil soup, beans, spinach, tofu, eggs or red meat if you eat it. '
            'Add something with vitamin C, like peppers or an orange, to '
            'soak up more iron.'),
    SelfCareIdea(
        'heat-pad',
        '♨️',
        'Heat pad time',
        'A warm pad or hot water bottle on your belly or lower back for 20 '
            'minutes can ease cramps. Wrap it so it is warm, not hot.'),
    SelfCareIdea('gentle-yoga', '🧘', 'Gentle yoga',
        'Child\'s pose, cat-cow and legs up the wall. Slow, soft, no goals.'),
    SelfCareIdea('warm-drink', '🫖', 'Something warm to sip',
        'Ginger or peppermint tea, or warm water with lemon.'),
    SelfCareIdea('rest-permission', '🛋️', 'Permission to rest',
        'Cancel one thing you don\'t need to do today. Blanket mode is valid.'),
    _calmVideos,
  ],
  Phase.follicular: [
    SelfCareIdea(
        'fresh-air',
        '🌤️',
        'A walk with a view',
        'Energy often rises after your period. A short walk outside is a '
            'lovely way to use it.'),
    SelfCareIdea(
        'try-something',
        '🎨',
        'Try something new',
        'A new recipe, class or playlist. Your brain tends to enjoy novelty '
            'this week.'),
    SelfCareIdea('iron-refill', '🥚', 'Refill after your period',
        'Keep some iron-rich foods going: beans, greens, eggs, fish or meat.'),
    SelfCareIdea('flow-yoga', '🧘', 'A flowing yoga session',
        'A slightly livelier stretch, like sun salutations, if it feels good.'),
    _calmVideos,
  ],
  Phase.ovulation: [
    SelfCareIdea('social', '☕', 'See a friend',
        'Mid-cycle often feels more social. A coffee date or a long call.'),
    SelfCareIdea('hydrate', '💧', 'Water bottle buddy',
        'Keep water nearby. You might feel warmer around now.'),
    SelfCareIdea('move-more', '💃', 'Move how you like',
        'Dance in the kitchen, swim, cycle. Whatever feels fun.'),
    _calmVideos,
  ],
  Phase.luteal: [
    SelfCareIdea(
        'magnesium-snacks',
        '🍫',
        'Cozy, steady snacks',
        'Dark chocolate, nuts, seeds, bananas and oats keep energy steady '
            'and are rich in magnesium.'),
    SelfCareIdea('slow-yoga', '🧘', 'Slow yoga or stretching',
        'Gentle twists and forward folds. Ten minutes is plenty.'),
    SelfCareIdea('less-caffeine', '🍵', 'Swap one coffee',
        'Try a decaf or herbal tea in the afternoon to help sleep and mood.'),
    SelfCareIdea(
        'journal',
        '📓',
        'Brain dump',
        'Write down whatever is buzzing around. Paper holds it so you don\'t '
            'have to.'),
    _calmVideos,
  ],
  Phase.lateLuteal: [
    SelfCareIdea(
        'early-sleep',
        '🌙',
        'Early night',
        'Go to bed 30 minutes earlier this week. Dim lights, phone across the '
            'room.'),
    SelfCareIdea(
        'heat-pad-ready',
        '♨️',
        'Heat pad on standby',
        'Your period may be close. Charge the heat pad and stock your '
            'favourite supplies.'),
    SelfCareIdea('less-salt', '🧂', 'Go easy on salt',
        'Less salty food and more water can calm pre-period bloating.'),
    SelfCareIdea('warm-bath', '🛁', 'Warm bath or shower',
        'Warmth relaxes tense muscles and helps you wind down.'),
    SelfCareIdea('soft-boundaries', '🫶', 'Soft boundaries',
        'It\'s okay to say "not this week" to big plans or big decisions.'),
    _calmVideos,
  ],
};

/// Extra ideas when she is in perimenopause mode.
const perimenopauseSelfCare = <SelfCareIdea>[
  SelfCareIdea(
      'cool-down',
      '🧊',
      'Cooling kit',
      'Layers you can peel off, a fan by the bed and a glass of cold water '
          'for hot flashes.'),
  SelfCareIdea(
      'bone-foods',
      '🥛',
      'Bone-friendly foods',
      'Calcium (yogurt, tofu, almonds, leafy greens) and vitamin D help '
          'protect your bones.'),
  SelfCareIdea(
      'strength',
      '🏋️',
      'A little strength work',
      'Squats, wall push-ups or light weights twice a week support bones, '
          'joints and mood.'),
  SelfCareIdea('sleep-rhythm', '🌙', 'Same bedtime, cool room',
      'A regular bedtime and a cool, dark bedroom make night sweats easier.'),
];

/// Ideas that don't depend on her cycle, used before she has logged one.
const everydaySelfCare = <SelfCareIdea>[
  SelfCareIdea('walk', '🌿', 'A slow walk',
      'Ten minutes outside, no podcast. Just look at things.'),
  SelfCareIdea('early-sleep-any', '🌙', 'Early night',
      'Bed 30 minutes earlier. Future you says thanks.'),
  SelfCareIdea('warm-drink-any', '🫖', 'Something warm to sip',
      'Tea, cocoa or warm water with lemon.'),
  _calmVideos,
];

/// Up to [count] ideas for today. [seed] (for example the day of the year)
/// rotates them so the list feels fresh each day. Perimenopause ideas are
/// mixed in when [perimenopause] is true; a calm video is always offered.
List<SelfCareIdea> selfCareFor(
  Phase? phase, {
  bool perimenopause = false,
  int seed = 0,
  int count = 3,
}) {
  final base = phase == null ? everydaySelfCare : selfCareByPhase[phase]!;
  final pool = [
    for (final i in base)
      if (i.action != SelfCareAction.calmVideos) i,
  ];
  final picks = <SelfCareIdea>[];
  if (perimenopause) {
    picks.add(perimenopauseSelfCare[seed.abs() % perimenopauseSelfCare.length]);
  }
  final start = seed.abs() % pool.length;
  for (var k = 0; k < pool.length && picks.length < count - 1; k++) {
    picks.add(pool[(start + k) % pool.length]);
  }
  picks.add(_calmVideos);
  return picks.take(count).toList();
}

String phaseCareHeadline(Phase? phase) => switch (phase) {
      null => 'Cozy ideas for today',
      Phase.menstrual => 'Period days: warmth, iron and rest',
      Phase.follicular => 'After your period: energy is coming back',
      Phase.ovulation => 'Mid-cycle: a little sparkle',
      Phase.luteal => 'Second half: steady and gentle',
      Phase.lateLuteal => 'Pre-period: soft landing',
    };
