import 'package:cozymoon/content/picks.dart';
import 'package:cozymoon/widgets/cozy_picks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('no link is built while the affiliate tag is empty', () {
    expect(amazonAssociatesTag, isEmpty,
        reason: 'tag is set only by the owner');
    for (final p in cozyPicks) {
      expect(p.url, isNull);
    }
  });

  test('picks are comfort ideas with a disclosure and no medical claims', () {
    expect(cozyPicks, isNotEmpty);
    expect(affiliateDisclosure, contains('commission'));
    expect(affiliateDisclosure, contains('not medical advice'));
  });

  testWidgets('the card stays hidden without a tag', (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: CozyPicksCard())));
    expect(find.byKey(const Key('cozy-picks')), findsNothing);
    expect(find.textContaining('Affiliate links'), findsNothing);
  });
}
