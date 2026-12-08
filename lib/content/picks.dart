// "Cozy picks": a few everyday comfort items, shown as affiliate search links.
//
// Off until [amazonAssociatesTag] is set to her own Associates tag (for example
// "yourtag-20"). With no tag, the card stays hidden, so no link ever goes out
// without disclosure and tracking the owner has chosen.
//
// Picks are ideas for comfort, never medical advice or product claims.

const amazonAssociatesTag = '';

/// Shown on every card with links, as the programme requires.
const affiliateDisclosure =
    'Affiliate links: CozyMoon may earn a small commission if you buy through '
    'them, at no extra cost to you. These are comfort ideas, not medical advice.';

class CozyPick {
  const CozyPick(
      {required this.emoji, required this.title, required this.search});
  final String emoji;
  final String title;

  /// The search words sent to the shop.
  final String search;

  /// The link with the tag, or null while the tag is not set.
  Uri? get url {
    if (amazonAssociatesTag.isEmpty) return null;
    return Uri.https('www.amazon.com', '/s', {
      'k': search,
      'tag': amazonAssociatesTag,
    });
  }
}

const cozyPicks = <CozyPick>[
  CozyPick(
      emoji: '🔥',
      title: 'Heat patch for cramps',
      search: 'reusable heat patch for cramps'),
  CozyPick(
      emoji: '🧊',
      title: 'Cooling pillowcase',
      search: 'cooling pillowcase night sweats'),
  CozyPick(emoji: '😴', title: 'Silk sleep mask', search: 'silk sleep mask'),
  CozyPick(
      emoji: '🫖',
      title: 'Caffeine-free herbal tea',
      search: 'caffeine free herbal sleep tea'),
];
