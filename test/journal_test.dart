import 'package:cozymoon/journal/journal_models.dart';
import 'package:cozymoon/journal/journal_store.dart';
import 'package:cozymoon/journal/streaks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final today = DateTime(2026, 12, 3);
DateTime ago(int n) => DateTime(2026, 12, 3 - n);

/// Words a gentle streak never uses.
const _harsh = [
  'lost',
  'lose',
  'broke',
  'break',
  'missed',
  'miss ',
  'fail',
  'reset',
  'gone',
  'behind',
  'ruin',
  'shame',
  'only',
  'don\'t forget',
  'should',
];

void main() {
  group('computeStreak', () {
    test('is empty with no pages', () {
      final s = computeStreak([], today);
      expect(s.current, 0);
      expect(s.total, 0);
      expect(s.week, everyElement(isFalse));
    });

    test('counts consecutive days', () {
      final s = computeStreak([ago(0), ago(1), ago(2)], today);
      expect(s.current, 3);
      expect(s.todayDone, isTrue);
      expect(s.thisWeek, 3);
    });

    test('rest days keep the glow going', () {
      // Wrote 0, 3 and 5 days ago: gaps of two rest days each.
      final s = computeStreak([ago(0), ago(3), ago(5)], today, restDays: 2);
      expect(s.current, 3);
      // With one rest day the run is just today.
      expect(
          computeStreak([ago(0), ago(3), ago(5)], today, restDays: 1).current,
          1);
    });

    test('today not written yet still glows within the rest window', () {
      expect(computeStreak([ago(1), ago(2)], today).current, 2);
      expect(computeStreak([ago(3)], today, restDays: 2).current, 1);
      expect(computeStreak([ago(4)], today, restDays: 2).current, 0);
    });

    test('total counts every page, so badges are never taken away', () {
      final s = computeStreak([ago(40), ago(30), ago(20)], today);
      expect(s.current, 0);
      expect(s.total, 3);
      expect(
          earnedBadges(s.total).map((b) => b.name), ['First seed', 'Seedling']);
    });

    test('ignores duplicates, times of day and future dates', () {
      final s = computeStreak([
        DateTime(2026, 12, 3, 8),
        DateTime(2026, 12, 3, 22),
        DateTime(2026, 12, 9),
      ], today);
      expect(s.total, 1);
      expect(s.current, 1);
    });

    test('the week is oldest first and ends today', () {
      final s = computeStreak([ago(6), ago(0)], today);
      expect(s.week, [true, false, false, false, false, false, true]);
      expect(s.thisWeek, 2);
    });
  });

  group('badges', () {
    test('next badge counts up', () {
      expect(nextBadge(0)!.name, 'First seed');
      expect(nextBadge(5)!.pages, 7);
      expect(nextBadge(100), isNull);
    });
  });

  group('gentle messages', () {
    final cases = <CozyStreak>[
      CozyStreak.empty,
      computeStreak([ago(0)], today),
      computeStreak([ago(0), ago(1), ago(2), ago(3)], today),
      computeStreak([ago(1)], today),
      computeStreak([ago(20), ago(21)], today),
    ];

    test('never use loss or guilt language', () {
      for (final s in cases) {
        for (final text in [gentleNote(s), savedNote(s)]) {
          for (final word in _harsh) {
            expect(text.toLowerCase(), isNot(contains(word)),
                reason: '"$text" contains "$word"');
          }
        }
      }
    });

    test('welcome her back warmly after a break', () {
      expect(gentleNote(computeStreak([ago(20), ago(21)], today)),
          contains('Welcome back'));
    });

    test('celebrate a new badge on save', () {
      final s = computeStreak([ago(0), ago(1), ago(2)], today);
      expect(savedNote(s), contains('Seedling'));
    });
  });

  group('JournalEntry', () {
    test('round-trips through JSON', () {
      final e = JournalEntry(
        date: DateTime(2026, 12, 3, 21, 30),
        weather: InnerWeather.foggy,
        energy: 2,
        body: {BodyFeel.achy, BodyFeel.cozy},
        goodThing: 'Hot chocolate',
        note: 'Slow day.',
      );
      final back = JournalEntry.fromJson(e.toJson())!;
      expect(back.date, DateTime(2026, 12, 3));
      expect(back.weather, InnerWeather.foggy);
      expect(back.energy, 2);
      expect(back.body, {BodyFeel.achy, BodyFeel.cozy});
      expect(back.goodThing, 'Hot chocolate');
      expect(back.note, 'Slow day.');
    });

    test('skips unknown values from older or newer versions', () {
      final back = JournalEntry.fromJson({
        'date': '2026-12-03',
        'weather': 'hail',
        'energy': 9,
        'body': ['achy', 'sparkly'],
      })!;
      expect(back.weather, isNull);
      expect(back.energy, isNull);
      expect(back.body, {BodyFeel.achy});
      expect(JournalEntry.fromJson({'date': 'nope'}), isNull);
    });

    test('knows when it is empty', () {
      expect(JournalEntry(date: today).isEmpty, isTrue);
      expect(JournalEntry(date: today, note: ' ').isEmpty, isTrue);
      expect(JournalEntry(date: today, energy: 3).isEmpty, isFalse);
    });
  });

  group('JournalController', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('saves, reloads, edits and deletes pages', () async {
      final j = JournalController(clock: () => DateTime(2026, 12, 3, 20));
      await j.load();
      await j.save(JournalEntry(date: ago(1), weather: InnerWeather.sunny));
      await j.save(JournalEntry(date: today, energy: 4));
      await j.save(JournalEntry(date: today, energy: 5)); // same day: edit

      final again = JournalController(clock: () => DateTime(2026, 12, 3, 20));
      await again.load();
      expect(again.entries.map((e) => e.date), [today, ago(1)]);
      expect(again.entryFor(today)!.energy, 5);
      expect(again.streak.current, 2);

      await again.delete(ago(1));
      expect(again.entries, hasLength(1));
    });

    test('an empty page removes that day', () async {
      final j = JournalController(clock: () => today);
      await j.load();
      await j.save(JournalEntry(date: today, note: 'hi'));
      await j.save(JournalEntry(date: today));
      expect(j.entries, isEmpty);
    });

    test('streak settings persist and shape the streak', () async {
      final j = JournalController(clock: () => today);
      await j.load();
      await j.save(JournalEntry(date: ago(4), note: 'a'));
      expect(j.streak.current, 0);
      await j
          .updateSettings(j.settings.copyWith(restDays: 3, showStreaks: false));
      expect(j.streak.current, 1);

      final again = JournalController(clock: () => today);
      await again.load();
      expect(again.settings.showStreaks, isFalse);
      expect(again.settings.restDays, 3);
    });

    test('erase clears pages and settings', () async {
      final j = JournalController(clock: () => today);
      await j.load();
      await j.save(JournalEntry(date: today, note: 'a'));
      await j.updateSettings(j.settings.copyWith(showStreaks: false));
      await j.eraseAll();
      final again = JournalController(clock: () => today);
      await again.load();
      expect(again.entries, isEmpty);
      expect(again.settings.showStreaks, isTrue);
    });

    test('a damaged save does not block the app', () async {
      SharedPreferences.setMockInitialValues(
          {'journal.entries.v1': '{not json'});
      final j = JournalController(clock: () => today);
      await j.load();
      expect(j.entries, isEmpty);
    });
  });
}
