import 'dart:math';

import 'package:cozymoon/lock/lock_controller.dart';
import 'package:cozymoon/lock/pin_hasher.dart';
import 'package:cozymoon/lock/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';

String hex(List<int> b) =>
    b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();

class _BrokenStore implements SecretStore {
  @override
  Future<String?> read(String key) => throw Exception('no keystore');
  @override
  Future<void> write(String key, String value) => throw Exception('nope');
  @override
  Future<void> delete(String key) => throw Exception('nope');
}

void main() {
  group('PBKDF2', () {
    test('matches the published PBKDF2-HMAC-SHA256 test vectors', () {
      expect(hex(pbkdf2Sha256('password'.codeUnits, 'salt'.codeUnits, 1)),
          '120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b');
      expect(hex(pbkdf2Sha256('password'.codeUnits, 'salt'.codeUnits, 2)),
          'ae4d0c95af6b46d32d0adff928f06dd02a303f8ef3c251dfd6e2d85a95474c43');
      expect(hex(pbkdf2Sha256('password'.codeUnits, 'salt'.codeUnits, 4096)),
          'c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a');
    });
  });

  group('PinHasher', () {
    const hasher = PinHasher(iterations: 50);

    test('verifies the right PIN and rejects others', () {
      final stored = hasher.hash('2468');
      expect(stored, isNot(contains('2468')));
      expect(hasher.verify('2468', stored), isTrue);
      expect(hasher.verify('2469', stored), isFalse);
      expect(hasher.verify('24680', stored), isFalse);
    });

    test('salts every hash', () {
      expect(hasher.hash('1111'), isNot(hasher.hash('1111')));
    });

    test('reads the iteration count from the stored value', () {
      final stored = const PinHasher(iterations: 7).hash('1234');
      expect(hasher.verify('1234', stored), isTrue);
    });

    test('rejects damaged values without throwing', () {
      expect(hasher.verify('1234', ''), isFalse);
      expect(hasher.verify('1234', r'pbkdf2-sha256$x$a$b'), isFalse);
      expect(hasher.verify('1234', r'pbkdf2-sha256$5$%%%$%%%'), isFalse);
    });
  });

  group('recovery codes', () {
    test('are three cozy words and a number', () {
      final code = generateRecoveryCode(Random(1));
      final parts = code.split('-');
      expect(parts, hasLength(4));
      for (final w in parts.take(3)) {
        expect(recoveryWords, contains(w));
      }
      expect(int.parse(parts.last), inInclusiveRange(10, 99));
    });

    test('forgive spaces, capitals and missing dashes', () {
      expect(normalizeRecoveryCode(' Maple Cocoa-fern 27 '),
          normalizeRecoveryCode('maple-cocoa-fern-27'));
    });
  });

  group('pauseAfter', () {
    test('is gentle and capped', () {
      expect(pauseAfter(4), Duration.zero);
      expect(pauseAfter(5), const Duration(seconds: 30));
      expect(pauseAfter(10), const Duration(minutes: 1));
      expect(pauseAfter(15), const Duration(minutes: 2));
      expect(pauseAfter(50), const Duration(minutes: 5));
    });
  });

  group('LockController', () {
    late MemorySecretStore store;
    late FakeBiometrics bio;
    late DateTime now;

    LockController make() => LockController(
          store: store,
          biometrics: bio,
          hasher: const PinHasher(iterations: 10),
          clock: () => now,
        );

    setUp(() {
      store = MemorySecretStore();
      bio = FakeBiometrics();
      now = DateTime(2026, 12, 3, 9);
    });

    test('is off until she turns it on', () async {
      final lock = make();
      await lock.load();
      expect(lock.enabled, isFalse);
      expect(lock.locked, isFalse);
    });

    test('stays off if secure storage is missing', () async {
      final lock =
          LockController(store: _BrokenStore(), biometrics: FakeBiometrics());
      await lock.load();
      expect(lock.enabled, isFalse);
    });

    test('stores only hashes, and locks on the next app start', () async {
      final lock = make();
      await lock.load();
      final code = await lock.enable('1357');
      expect(lock.locked, isFalse);
      expect(store.values.values.join(), isNot(contains('1357')));
      expect(store.values.values.join(),
          isNot(contains(normalizeRecoveryCode(code))));

      final reopened = make();
      await reopened.load();
      expect(reopened.locked, isTrue);
      expect(reopened.pinLength, 4);
      expect(await reopened.unlock('1357'), UnlockResult.unlocked);
      expect(reopened.locked, isFalse);
    });

    test('rejects PINs that are too short, too long or not digits', () async {
      final lock = make();
      await lock.load();
      expect(() => lock.enable('123'), throwsArgumentError);
      expect(() => lock.enable('1234567'), throwsArgumentError);
      expect(() => lock.enable('12a4'), throwsArgumentError);
    });

    test('pauses after five wrong tries, even across restarts', () async {
      final lock = make();
      await lock.load();
      await lock.enable('1357');
      lock.lockNow();
      for (var i = 0; i < 4; i++) {
        expect(await lock.unlock('0000'), UnlockResult.wrong);
      }
      expect(await lock.unlock('0000'), UnlockResult.coolingDown);
      // Even the right PIN waits during the pause.
      expect(await lock.unlock('1357'), UnlockResult.coolingDown);

      final reopened = make();
      await reopened.load();
      expect(reopened.pauseLeft, const Duration(seconds: 30));

      now = now.add(const Duration(seconds: 31));
      expect(await reopened.unlock('1357'), UnlockResult.unlocked);
      expect(reopened.failedTries, 0);
    });

    test('recovery code unlocks, then asks for a new PIN', () async {
      final lock = make();
      await lock.load();
      final code = await lock.enable('1357');
      lock.lockNow();
      expect(await lock.unlockWithRecoveryCode('wrong-words-here-11'),
          UnlockResult.wrong);
      expect(await lock.unlockWithRecoveryCode(code.toUpperCase()),
          UnlockResult.unlocked);
      expect(lock.needsNewPin, isTrue);
      await lock.changePin('97531');
      expect(lock.needsNewPin, isFalse);
      lock.lockNow();
      expect(await lock.unlock('1357'), UnlockResult.wrong);
      expect(await lock.unlock('97531'), UnlockResult.unlocked);
      // The recovery code keeps working after a PIN change.
      lock.lockNow();
      expect(await lock.unlockWithRecoveryCode(code), UnlockResult.unlocked);
    });

    test('a new recovery code replaces the old one', () async {
      final lock = make();
      await lock.load();
      final old = await lock.enable('1357');
      final fresh = await lock.newRecoveryCode();
      lock.lockNow();
      if (normalizeRecoveryCode(old) != normalizeRecoveryCode(fresh)) {
        expect(await lock.unlockWithRecoveryCode(old), UnlockResult.wrong);
      }
      expect(await lock.unlockWithRecoveryCode(fresh), UnlockResult.unlocked);
    });

    test('biometrics unlock only when available and turned on', () async {
      final lock = make();
      await lock.load();
      await lock.enable('1357');
      lock.lockNow();
      expect(await lock.unlockWithBiometrics(), isFalse);
      await lock.setUseBiometrics(true);
      bio.succeeds = false;
      expect(await lock.unlockWithBiometrics(), isFalse);
      expect(lock.locked, isTrue);
      bio.succeeds = true;
      expect(await lock.unlockWithBiometrics(), isTrue);
      expect(lock.locked, isFalse);
      expect(lock.needsNewPin, isFalse);

      lock.lockNow();
      expect(await lock.unlockWithBiometrics(forgotPin: true), isTrue);
      expect(lock.needsNewPin, isTrue);
    });

    test('biometrics stay off on phones without them', () async {
      bio.isAvailable = false;
      final lock = make();
      await lock.load();
      await lock.enable('1357');
      await lock.setUseBiometrics(true);
      expect(lock.useBiometrics, isFalse);
    });

    test('locks after time in the background, per her delay', () async {
      final lock = make();
      await lock.load();
      await lock.enable('1357');
      await lock.setDelay(LockDelay.oneMinute);

      lock.onBackgrounded();
      now = now.add(const Duration(seconds: 20));
      lock.onResumed();
      expect(lock.locked, isFalse);

      lock.onBackgrounded();
      now = now.add(const Duration(minutes: 2));
      lock.onResumed();
      expect(lock.locked, isTrue);

      await lock.unlock('1357');
      await lock.setDelay(LockDelay.immediately);
      lock.onBackgrounded();
      lock.onResumed();
      expect(lock.locked, isTrue);
    });

    test('does not relock while the fingerprint prompt is open', () async {
      final lock = make();
      await lock.load();
      await lock.enable('1357');
      await lock.setUseBiometrics(true);
      lock.lockNow();
      final pending = lock.unlockWithBiometrics();
      lock.onBackgrounded(); // the system prompt pauses the app
      await pending;
      lock.onResumed();
      expect(lock.locked, isFalse);
    });

    test('turning off forgets every secret', () async {
      final lock = make();
      await lock.load();
      await lock.enable('1357');
      await lock.setUseBiometrics(true);
      await lock.disable();
      expect(lock.enabled, isFalse);
      expect(store.values, isEmpty);
      final reopened = make();
      await reopened.load();
      expect(reopened.locked, isFalse);
    });
  });
}
