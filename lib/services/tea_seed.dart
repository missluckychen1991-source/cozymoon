import '../models/tea.dart';

/// Warm starter posts so nobody walks into an empty room. The same list lives
/// in functions/seed_posts.json for the shared server version.
List<TeaPost> seedPosts([DateTime? now]) {
  final base = now ?? DateTime.now();
  return [
    for (final p in _seed)
      TeaPost(
        id: p['id'] as String,
        alias: p['alias'] as String,
        tag: tagFromName(p['tag']),
        text: p['text'] as String,
        createdAt: base.subtract(Duration(hours: p['hoursAgo'] as int)),
        hugs: p['hugs'] as int,
        replies: [
          for (final (i, r)
              in (p['replies'] as List<Map<String, Object>>).indexed)
            TeaReply(
              id: '${p['id']}-r$i',
              alias: r['alias'] as String,
              text: r['text'] as String,
              hugs: r['hugs'] as int,
              createdAt: base.subtract(Duration(
                  minutes: ((p['hoursAgo'] as int) * 60 - 30 * (i + 1))
                      .clamp(1, 1 << 30))),
            ),
        ],
      ),
  ];
}

/// Adds any starter posts she doesn't have yet. New topics added in an app
/// update show up on tables that were seeded by an older version.
List<TeaPost> withMissingSeeds(List<TeaPost> posts, [DateTime? now]) {
  final have = {for (final p in posts) p.id};
  return [
    ...posts,
    for (final p in seedPosts(now))
      if (!have.contains(p.id)) p,
  ];
}

const List<Map<String, Object>> _seed = [
  {
    'id': "seed1",
    'alias': "Warm Ginger #27",
    'tag': "period",
    'text':
        "Day 2 cramps so bad I can't stand up straight, and my boss told me to 'just take an aspirin.' Ugh. How do you all get through work on day 2?",
    'hoursAgo': 3,
    'hugs': 29,
    'replies': <Map<String, Object>>[
      {
        'alias': "Quiet Fern #42",
        'text':
            "Heating pad under my desk and I block 20 minutes of 'focus time' in my calendar to lie on the floor. Nobody needs to know 😅",
        'hugs': 14
      },
      {
        'alias': "Minty Owl #18",
        'text':
            "Not medical advice, but starting ibuprofen the night before day 1 (with food) helps me way more than waiting. My doctor suggested it.",
        'hugs': 9
      },
      {
        'alias': "Sunny Plum #63",
        'text':
            "If it's so bad you can't stand, please mention it to a doctor. Mine turned out to be endometriosis and getting it checked changed everything 💛",
        'hugs': 11
      },
    ],
  },
  {
    'id': "seed2",
    'alias': "Sleepy Plum #12",
    'tag': "aging",
    'text':
        "Turning 37 next month and everyone around me has kids. Some days I love my quiet life, tonight I feel weirdly lonely. Anyone else?",
    'hoursAgo': 12,
    'hugs': 41,
    'replies': <Map<String, Object>>[
      {
        'alias': "Velvet Moth #33",
        'text':
            "43 here. The lonely nights still visit sometimes, but they pass. I started a Sunday dinner with two other childfree friends and it's my favourite thing.",
        'hugs': 18
      },
      {
        'alias': "Honey Chai #51",
        'text':
            "Both feelings can be true at once. Loving your life and missing something on a hard night is just being human.",
        'hugs': 22
      },
    ],
  },
  {
    'id': "seed3",
    'alias': "Cozy Matcha #19",
    'tag': "aging",
    'text':
        "Suddenly waking up at 3 AM sweaty the week before my period. I'm 39. Am I breaking?!",
    'hoursAgo': 28,
    'hugs': 17,
    'replies': <Map<String, Object>>[
      {
        'alias': "Rosy Clover #70",
        'text':
            "Happened to me at 38! Lighter sheets, a fan, and cutting late wine helped a lot. My doctor said hormone shifts in the late 30s can do this.",
        'hugs': 12
      },
      {
        'alias': "Calm Willow #24",
        'text':
            "Track it for two months. Seeing it was always days 24 to 28 made it way less scary for me.",
        'hugs': 8
      },
    ],
  },
  {
    'id': "seed4",
    'alias': "Brave Sparrow #45",
    'tag': "solo",
    'text':
        "Small win: I assembled a whole bookshelf by myself today. No help, no YouTube meltdown. Feeling unstoppable 💪",
    'hoursAgo': 5,
    'hugs': 56,
    'replies': <Map<String, Object>>[
      {
        'alias': "Lazy Otter #81",
        'text': "QUEEN. Next stop: putting up curtains without crying.",
        'hugs': 15
      },
      {
        'alias': "Soft Biscuit #29",
        'text': "This is the kind of post I come here for. Proud of you!",
        'hugs': 10
      },
      {
        'alias': "Gentle Cloud #66",
        'text': "The satisfaction of the last screw going in 😌",
        'hugs': 6
      },
    ],
  },
  {
    'id': "seed5",
    'alias': "Misty Lantern #38",
    'tag': "venting",
    'text':
        "My family keeps asking when I'll 'settle down.' I AM settled. I have a cat, a career and a very good couch.",
    'hoursAgo': 20,
    'hugs': 63,
    'replies': <Map<String, Object>>[
      {
        'alias': "Little Mochi #57",
        'text':
            "'I'm settled, just not in the way you pictured' is my go-to line. Then I change the subject to their garden.",
        'hugs': 19
      },
      {
        'alias': "Warm Peach #14",
        'text':
            "The couch is the most important part of settling down honestly.",
        'hugs': 24
      },
    ],
  },
  {
    'id': "seed6",
    'alias': "Quiet Owl #90",
    'tag': "period",
    'text':
        "Is it normal to crave ALL the carbs the week before my period? I ate a whole loaf of bread yesterday.",
    'hoursAgo': 40,
    'hugs': 33,
    'replies': <Map<String, Object>>[
      {
        'alias': "Cozy Fern #21",
        'text':
            "Totally normal! Progesterone rises and your body burns a bit more energy before your period. I keep oats and dark chocolate around so I'm not starving at midnight.",
        'hugs': 16
      },
      {
        'alias': "Sunny Willow #48",
        'text': "A loaf of bread is self-care and I won't hear otherwise 🍞",
        'hugs': 13
      },
    ],
  },
  {
    'id': "seed7",
    'alias': "Velvet Clover #16",
    'tag': "aging",
    'text':
        "Heard you lose muscle faster after 40. I'm 34 and have never lifted anything heavier than a laptop. Is it too late to start?",
    'hoursAgo': 72,
    'hugs': 25,
    'replies': <Map<String, Object>>[
      {
        'alias': "Calm Peach #77",
        'text':
            "Not too late at all! I started at 41 with resistance bands in my living room. Twice a week, 20 minutes. Stairs feel easier now.",
        'hugs': 14
      },
      {
        'alias': "Honey Sparrow #31",
        'text':
            "Your 30s are a great time to 'bank' muscle and bone. Bodyweight squats while the kettle boils count!",
        'hugs': 9
      },
    ],
  },
  {
    'id': "seed8",
    'alias': "Gentle Moth #59",
    'tag': "solo",
    'text':
        "Went to a restaurant alone for the first time. Was nervous for 5 minutes, then had the best pasta of my life in peace.",
    'hoursAgo': 96,
    'hugs': 48,
    'replies': <Map<String, Object>>[
      {
        'alias': "Rosy Biscuit #36",
        'text':
            "Solo dining is elite. Book + pasta + no one stealing your bread.",
        'hugs': 12
      },
      {
        'alias': "Minty Chai #85",
        'text':
            "Proud of you! Next level: solo movie at the cinema. Best seat, all the snacks.",
        'hugs': 8
      },
    ],
  },
  {
    'id': "seed9",
    'alias': "Moonlit Fig #24",
    'tag': "perimenopause",
    'text':
        "44 and my cycle has gone feral. 23 days, then 38, then 26. Nobody warned me it could start this early. Is this perimenopause? How did you know?",
    'hoursAgo': 2,
    'hugs': 33,
    'replies': <Map<String, Object>>[
      {
        'alias': "Cedar Chai #58",
        'text':
            "Same at 43! Irregular cycles were my first sign, then the 3 a.m. wake-ups. Logging my cycles for a few months made the doctor chat so much easier.",
        'hugs': 17
      },
      {
        'alias': "Soft Clover #09",
        'text':
            "My doctor said it's very common in the 40s, but she still checked my thyroid and iron to rule other stuff out. Worth asking for that.",
        'hugs': 12
      },
      {
        'alias': "Plum Lantern #71",
        'text':
            "Reminder from someone who learned the hard way: you can still get pregnant in perimenopause. Keep the contraception going until your doctor says stop 🙃",
        'hugs': 21
      },
    ],
  },
  {
    'id': "seed10",
    'alias': "Velvet Kettle #36",
    'tag': "perimenopause",
    'text':
        "Night sweats again. Changed my pajamas twice and I'm wide awake at 3 a.m. What actually helps you sleep through hot flashes?",
    'hoursAgo': 7,
    'hugs': 38,
    'replies': <Map<String, Object>>[
      {
        'alias': "Breezy Moth #44",
        'text':
            "Fan pointed at the bed, a breathable sheet, and a second pillowcase in the freezer. Swapping it mid-night feels like a spa.",
        'hugs': 19
      },
      {
        'alias': "Honey Fern #15",
        'text':
            "Cutting wine on weeknights helped me more than I wanted it to 😅 Slow breathing when a flash starts takes the panic out of it too.",
        'hugs': 11
      },
      {
        'alias': "Amber Owl #62",
        'text':
            "If it's wrecking your sleep, tell your doctor. There are hormone and non-hormone options now. I waited two years and wish I hadn't.",
        'hugs': 16
      },
    ],
  },
  {
    'id': "seed11",
    'alias': "Foggy Biscuit #53",
    'tag': "perimenopause",
    'text':
        "Forgot a word mid-sentence in a meeting today and my face went hot. Brain fog in your 40s is so humbling. Does it get better?",
    'hoursAgo': 20,
    'hugs': 27,
    'replies': <Map<String, Object>>[
      {
        'alias': "Sage Teacup #31",
        'text':
            "From what my doctor said, it often eases once hormones settle. Sleep made the biggest difference for me. Bad sleep week = word soup week.",
        'hugs': 13
      },
      {
        'alias': "Lemon Sparrow #67",
        'text':
            "I keep a notes app for everything now and call it my second brain. No shame, it's just a tool.",
        'hugs': 8
      },
    ],
  },
  {
    'id': "seed12",
    'alias': "Cosy Ginger #48",
    'tag': "period",
    'text':
        "Cramps hit the second I got on the bus home. What's your best trick for when you're out and can't lie down?",
    'hoursAgo': 5,
    'hugs': 24,
    'replies': <Map<String, Object>>[
      {
        'alias': "Warm Pebble #19",
        'text':
            "Stick-on heat patches! They go under your clothes and nobody knows. I keep two in every bag.",
        'hugs': 15
      },
      {
        'alias': "Quiet Willow #26",
        'text':
            "Slow belly breathing, out longer than in, and pressing my palm low on my belly. Sounds silly, takes the edge off.",
        'hugs': 9
      },
      {
        'alias': "Minty Plum #77",
        'text':
            "I take my pain reliever as soon as the first twinge starts instead of waiting. Check with your pharmacist which one suits you.",
        'hugs': 7
      },
    ],
  },
  {
    'id': "seed13",
    'alias': "Rosy Comet #11",
    'tag': "period",
    'text':
        "My cramps used to be mild and now at 41 they're worse and my periods are heavier. Normal getting-older stuff or something to check?",
    'hoursAgo': 30,
    'hugs': 31,
    'replies': <Map<String, Object>>[
      {
        'alias': "Kind Thistle #40",
        'text':
            "Please get it checked! Mine was fibroids, really common in the 40s and very treatable. A change from your normal is always worth a mention.",
        'hugs': 18
      },
      {
        'alias': "Oat Latte #22",
        'text':
            "Heavier periods left me low on iron and exhausted. A simple blood test showed it. Ask for one if you're tired all the time.",
        'hugs': 12
      },
      {
        'alias': "Velvet Fern #59",
        'text':
            "Logging flow and pain for two cycles before my appointment helped so much. The doctor took it seriously straight away 💛",
        'hugs': 10
      },
    ],
  },
];
