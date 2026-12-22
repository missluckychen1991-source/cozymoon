import 'package:cozymoon/app_state.dart';
import 'package:cozymoon/cycle/cycle_models.dart';
import 'package:cozymoon/cycle/cycle_store.dart';
import 'package:cozymoon/journal/journal_store.dart';
import 'package:cozymoon/lock/lock_controller.dart';
import 'package:cozymoon/lock/pin_hasher.dart';
import 'package:cozymoon/lock/secret_store.dart';
import 'package:cozymoon/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

late MemorySecretStore secrets;
late FakeBiometrics bio;

LockController _lock() => LockController(
    store: secrets, biometrics: bio, hasher: const PinHasher(iterations: 5));

class FakeCloud extends NoCloud {
  final docs = <String, DayLog>{};
  @override
  bool get available => true;
  @override
  Future<List<DayLog>> fetchAll() async => docs.values.toList();
  @override
  Future<void> put(DayLog log) async => docs[log.key] = log;
  @override
  Future<void> deleteEverything() async => docs.clear();
}

Future<AppState> _state({CycleCloud? cloud}) async {
  final state = AppState(
    cycleTracker: CycleController(cloud: cloud),
    lock: _lock(),
    journal: JournalController(clock: () => DateTime(2026, 12, 3, 20)),
  );
  await state.load();
  return state;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _start(WidgetTester tester, AppState state) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(CozyMoonApp(state: state));
  await _settle(tester);
}

Future<void> _type(WidgetTester tester, String digits) async {
  for (final d in digits.split('')) {
    await tester.tap(find.byKey(Key('pin-$d')));
    await tester.pump();
  }
  await _settle(tester);
}

/// Sets up a lock as if she turned it on in an earlier session.
Future<String> _existingLock(String pin) async {
  final lock = _lock();
  await lock.load();
  return lock.enable(pin);
}

Future<void> _skipOnboarding(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('skip')));
  await _settle(tester);
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    secrets = MemorySecretStore();
    bio = FakeBiometrics();
  });

  testWidgets('with the lock on, the app opens locked and the PIN unlocks',
      (tester) async {
    await _existingLock('2580');
    await _start(tester, await _state());

    expect(find.byKey(const Key('lock-screen')), findsOneWidget);
    expect(find.byKey(const Key('skip')).hitTestable(), findsNothing);

    await _type(tester, '1111');
    expect(find.text('Hmm, not quite. Take your time.'), findsOneWidget);
    expect(find.byKey(const Key('lock-screen')), findsOneWidget);

    await _type(tester, '2580');
    expect(find.byKey(const Key('lock-screen')), findsNothing);
    expect(find.byKey(const Key('skip')), findsOneWidget);
  });

  testWidgets('forgot PIN: recovery code, then a new PIN', (tester) async {
    final code = await _existingLock('2580');
    final state = await _state();
    await _start(tester, state);

    await tester.tap(find.byKey(const Key('forgot-pin')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('forgot-recovery')));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('recovery-input')), code);
    await tester.tap(find.byKey(const Key('recovery-submit')));
    await _settle(tester);

    expect(find.text('Choose a new PIN'), findsOneWidget);
    await _type(tester, '1357');
    await tester.tap(find.byKey(const Key('pin-next')));
    await _settle(tester);
    await _type(tester, '1357');

    expect(find.byKey(const Key('lock-screen')), findsNothing);
    state.lock.lockNow();
    await _settle(tester);
    await _type(tester, '1357');
    expect(find.byKey(const Key('lock-screen')), findsNothing);
  });

  testWidgets('fingerprint unlocks right away when turned on', (tester) async {
    await _existingLock('2580');
    final pre = _lock();
    await pre.load();
    await pre.setUseBiometrics(true);

    await _start(tester, await _state());
    expect(bio.prompts, 1);
    expect(find.byKey(const Key('lock-screen')), findsNothing);
  });

  testWidgets(
      'start fresh from the lock screen erases the phone, not the backup',
      (tester) async {
    await _existingLock('2580');
    final cloud = FakeCloud();
    final state = await _state(cloud: cloud);
    final tracker = state.cycleTracker;
    await tracker.updateSettings(tracker.settings.copyWith(cloudBackup: true));
    await tracker.logPeriod(tracker.today, tracker.today);
    await _start(tester, state);

    await tester.tap(find.byKey(const Key('forgot-pin')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('forgot-erase')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('erase-confirm')));
    await _settle(tester);

    expect(tracker.logs, isEmpty);
    expect(cloud.docs, hasLength(1));
    expect(state.lock.enabled, isFalse);
    expect(secrets.values, isEmpty);
    expect(find.byKey(const Key('lock-screen')), findsNothing);
    expect(find.byKey(const Key('skip')), findsOneWidget);
  });

  testWidgets('turn the lock on from Settings and it locks in the background',
      (tester) async {
    final state = await _state();
    await _start(tester, state);
    await _skipOnboarding(tester);

    await tester.tap(find.byTooltip('Settings'));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('open-privacy-lock')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('lock-turn-on')));
    await _settle(tester);

    await _type(tester, '4321');
    await tester.tap(find.byKey(const Key('pin-next')));
    await _settle(tester);
    await _type(tester, '4320'); // a slip
    expect(find.textContaining('didn\'t quite match'), findsOneWidget);
    await _type(tester, '4321');
    await tester.tap(find.byKey(const Key('pin-next')));
    await _settle(tester);
    await _type(tester, '4321');

    expect(find.byKey(const Key('recovery-code')), findsOneWidget);
    await tester.tap(find.byKey(const Key('recovery-saved')));
    await _settle(tester);
    expect(state.lock.enabled, isTrue);
    expect(find.byKey(const Key('lock-turn-off')), findsOneWidget);

    // Fingerprint was offered and turned on; let this one not match.
    expect(state.lock.useBiometrics, isTrue);
    bio.succeeds = false;

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await _settle(tester);
    expect(find.byKey(const Key('privacy-cover')), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await _settle(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _settle(tester);
    expect(find.byKey(const Key('lock-screen')), findsOneWidget);
    expect(bio.prompts, 1);

    await _type(tester, '4321');
    // Back where she was.
    expect(find.byKey(const Key('lock-turn-off')), findsOneWidget);
  });

  testWidgets('journal: write a page and see the gentle streak',
      (tester) async {
    final state = await _state();
    await _start(tester, state);
    await _skipOnboarding(tester);

    await tester.scrollUntilVisible(find.byKey(const Key('open-journal')), 200);
    await _settle(tester);
    expect(find.textContaining('No pressure, ever'), findsOneWidget);
    await tester.tap(find.byKey(const Key('open-journal')));
    await _settle(tester);
    expect(find.byKey(const Key('streak-card')), findsOneWidget);

    await tester.tap(find.byKey(const Key('journal-write')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('weather-foggy')));
    await tester.tap(find.byKey(const Key('energy-2')));
    await tester.ensureVisible(find.byKey(const Key('body-achy')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('body-achy')));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('journal-good')), 'Warm socks');
    await tester.ensureVisible(find.byKey(const Key('journal-save')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('journal-save')));
    await _settle(tester);

    expect(state.journal.entries, hasLength(1));
    expect(state.journal.entries.first.body.single.name, 'achy');
    expect(find.textContaining('Thanks for checking in'), findsOneWidget);
    expect(find.textContaining('Warm socks'), findsOneWidget);
    expect(find.textContaining('🕯️'), findsOneWidget);

    // Streaks are easy to turn off.
    await tester.tap(find.byKey(const Key('journal-settings')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('streaks-switch')));
    await _settle(tester);
    expect(state.journal.settings.showStreaks, isFalse);
    await tester.tapAt(const Offset(20, 20));
    await _settle(tester);
    expect(find.byKey(const Key('streak-card')), findsNothing);
  });
}
