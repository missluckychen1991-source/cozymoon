import 'package:flutter/foundation.dart';

import 'pin_hasher.dart';
import 'secret_store.dart';

/// How long CozyMoon can sit in the background before it asks for the PIN.
enum LockDelay { immediately, oneMinute, fiveMinutes }

extension LockDelayInfo on LockDelay {
  Duration get duration => switch (this) {
        LockDelay.immediately => Duration.zero,
        LockDelay.oneMinute => const Duration(minutes: 1),
        LockDelay.fiveMinutes => const Duration(minutes: 5),
      };

  String get label => switch (this) {
        LockDelay.immediately => 'Right away',
        LockDelay.oneMinute => 'After 1 minute',
        LockDelay.fiveMinutes => 'After 5 minutes',
      };
}

enum UnlockResult { unlocked, wrong, coolingDown }

/// Smallest and largest PIN she can choose.
const minPinLength = 4;
const maxPinLength = 6;

/// Wrong tries allowed before a short pause.
const triesBeforePause = 5;

/// The pause after every [triesBeforePause] wrong tries: 30 seconds, then 1,
/// 2 and 4 minutes, never more than 5.
Duration pauseAfter(int failedTries) {
  if (failedTries < triesBeforePause) return Duration.zero;
  final rounds = failedTries ~/ triesBeforePause;
  final seconds = 30 * (1 << (rounds - 1).clamp(0, 4));
  return Duration(seconds: seconds.clamp(30, 300));
}

/// The optional privacy lock that keeps her journal and health data behind
/// a PIN (and fingerprint or face, if she likes).
///
/// Only salted hashes of the PIN and recovery code are stored, in the
/// phone's secure storage.
class LockController extends ChangeNotifier {
  LockController({
    SecretStore? store,
    Biometrics? biometrics,
    this.hasher = const PinHasher(),
    DateTime Function()? clock,
  })  : _store = store ?? SecureSecretStore(),
        _bio = biometrics ?? DeviceBiometrics(),
        _clock = clock ?? DateTime.now;

  final SecretStore _store;
  final Biometrics _bio;
  final PinHasher hasher;
  final DateTime Function() _clock;

  static const _kPin = 'lock.pin';
  static const _kPinLength = 'lock.pinLength';
  static const _kRecovery = 'lock.recovery';
  static const _kBiometrics = 'lock.biometrics';
  static const _kDelay = 'lock.delay';
  static const _kFailed = 'lock.failed';
  static const _kPausedUntil = 'lock.pausedUntil';

  String? _pinHash;
  String? _recoveryHash;
  int _pinLength = minPinLength;
  bool _locked = false;
  bool _useBiometrics = false;
  bool _biometricsAvailable = false;
  LockDelay _delay = LockDelay.immediately;
  int _failed = 0;
  DateTime? _pausedUntil;
  DateTime? _backgroundedAt;
  bool _authInProgress = false;
  bool _needsNewPin = false;

  bool get enabled => _pinHash != null;
  bool get locked => enabled && _locked;
  int get pinLength => _pinLength;
  bool get useBiometrics => _useBiometrics && _biometricsAvailable;
  bool get biometricsAvailable => _biometricsAvailable;
  LockDelay get delay => _delay;
  int get failedTries => _failed;
  bool get hasRecoveryCode => _recoveryHash != null;

  /// True after she unlocked with her recovery code (or biometrics from the
  /// "forgot PIN" screen) and still needs to choose a new PIN.
  bool get needsNewPin => _needsNewPin;

  /// How long until she can try again, or zero.
  Duration get pauseLeft {
    final until = _pausedUntil;
    if (until == null) return Duration.zero;
    final left = until.difference(_clock());
    return left.isNegative ? Duration.zero : left;
  }

  Future<void> load() async {
    try {
      _pinHash = await _store.read(_kPin);
      _recoveryHash = await _store.read(_kRecovery);
      _pinLength =
          int.tryParse(await _store.read(_kPinLength) ?? '') ?? minPinLength;
      _useBiometrics = await _store.read(_kBiometrics) == 'on';
      final delayName = await _store.read(_kDelay);
      _delay = LockDelay.values.where((d) => d.name == delayName).firstOrNull ??
          LockDelay.immediately;
      _failed = int.tryParse(await _store.read(_kFailed) ?? '') ?? 0;
      final paused = await _store.read(_kPausedUntil);
      _pausedUntil = paused == null ? null : DateTime.tryParse(paused);
    } catch (_) {
      // No secure storage (for example in tests): the lock stays off.
      _pinHash = null;
    }
    // Only ask the phone about fingerprints once the lock is in use.
    if (enabled) await refreshBiometrics();
    // Opening the app always asks first.
    _locked = enabled;
    notifyListeners();
  }

  /// Checks whether this phone has fingerprint or face unlock set up.
  Future<void> refreshBiometrics() async {
    final available = await _bio.available();
    if (available == _biometricsAvailable) return;
    _biometricsAvailable = available;
    notifyListeners();
  }

  /// Turns the lock on. Returns her new recovery code, to show once.
  Future<String> enable(String pin) async {
    _checkPin(pin);
    await _savePin(pin);
    final code = await _newRecoveryCode();
    await refreshBiometrics();
    _locked = false;
    _needsNewPin = false;
    await _resetFailures();
    notifyListeners();
    return code;
  }

  Future<UnlockResult> unlock(String pin) async {
    if (!enabled) return UnlockResult.unlocked;
    if (pauseLeft > Duration.zero) return UnlockResult.coolingDown;
    if (hasher.verify(pin, _pinHash!)) {
      _locked = false;
      await _resetFailures();
      notifyListeners();
      return UnlockResult.unlocked;
    }
    await _addFailure();
    return pauseLeft > Duration.zero
        ? UnlockResult.coolingDown
        : UnlockResult.wrong;
  }

  /// Fingerprint, face or phone screen lock. With [forgotPin], she is asked
  /// to choose a new PIN right after.
  Future<bool> unlockWithBiometrics({bool forgotPin = false}) async {
    if (!enabled || !useBiometrics) return false;
    _authInProgress = true;
    try {
      final ok = await _bio.authenticate('Unlock CozyMoon');
      if (!ok) return false;
      _locked = false;
      _needsNewPin = forgotPin;
      await _resetFailures();
      notifyListeners();
      return true;
    } finally {
      _authInProgress = false;
    }
  }

  /// The "forgot my PIN" path: the code unlocks, then she picks a new PIN.
  Future<UnlockResult> unlockWithRecoveryCode(String code) async {
    if (!enabled || _recoveryHash == null) return UnlockResult.wrong;
    if (pauseLeft > Duration.zero) return UnlockResult.coolingDown;
    if (hasher.verify(normalizeRecoveryCode(code), _recoveryHash!)) {
      _locked = false;
      _needsNewPin = true;
      await _resetFailures();
      notifyListeners();
      return UnlockResult.unlocked;
    }
    await _addFailure();
    return pauseLeft > Duration.zero
        ? UnlockResult.coolingDown
        : UnlockResult.wrong;
  }

  /// Sets a new PIN while unlocked. Keeps the current recovery code.
  Future<void> changePin(String pin) async {
    if (locked) throw StateError('Unlock first');
    _checkPin(pin);
    await _savePin(pin);
    _needsNewPin = false;
    notifyListeners();
  }

  /// Checks the PIN without changing anything, for settings changes.
  bool checkPin(String pin) => enabled && hasher.verify(pin, _pinHash!);

  /// Makes a fresh recovery code; the old one stops working.
  Future<String> newRecoveryCode() async {
    if (locked) throw StateError('Unlock first');
    final code = await _newRecoveryCode();
    notifyListeners();
    return code;
  }

  Future<void> setUseBiometrics(bool on) async {
    _useBiometrics = on;
    await _store.write(_kBiometrics, on ? 'on' : 'off');
    notifyListeners();
  }

  Future<void> setDelay(LockDelay delay) async {
    _delay = delay;
    await _store.write(_kDelay, delay.name);
    notifyListeners();
  }

  void lockNow() {
    if (!enabled) return;
    _locked = true;
    notifyListeners();
  }

  /// The app went to the background.
  void onBackgrounded() {
    if (!enabled || _locked || _authInProgress) return;
    _backgroundedAt ??= _clock();
  }

  /// The app came back. Locks if it was away at least [delay].
  void onResumed() {
    final since = _backgroundedAt;
    _backgroundedAt = null;
    if (!enabled || _locked || since == null) return;
    if (_clock().difference(since) >= _delay.duration) lockNow();
  }

  /// Turns the lock off and forgets every secret.
  Future<void> disable() async {
    for (final k in [
      _kPin,
      _kPinLength,
      _kRecovery,
      _kBiometrics,
      _kDelay,
      _kFailed,
      _kPausedUntil,
    ]) {
      try {
        await _store.delete(k);
      } catch (_) {}
    }
    _pinHash = null;
    _recoveryHash = null;
    _useBiometrics = false;
    _delay = LockDelay.immediately;
    _failed = 0;
    _pausedUntil = null;
    _locked = false;
    _needsNewPin = false;
    notifyListeners();
  }

  void _checkPin(String pin) {
    if (pin.length < minPinLength ||
        pin.length > maxPinLength ||
        !RegExp(r'^\d+$').hasMatch(pin)) {
      throw ArgumentError('A PIN is $minPinLength to $maxPinLength digits');
    }
  }

  Future<void> _savePin(String pin) async {
    _pinHash = hasher.hash(pin);
    _pinLength = pin.length;
    await _store.write(_kPin, _pinHash!);
    await _store.write(_kPinLength, '$_pinLength');
  }

  Future<String> _newRecoveryCode() async {
    final code = generateRecoveryCode();
    _recoveryHash = hasher.hash(normalizeRecoveryCode(code));
    await _store.write(_kRecovery, _recoveryHash!);
    return code;
  }

  Future<void> _addFailure() async {
    _failed++;
    await _store.write(_kFailed, '$_failed');
    if (_failed % triesBeforePause == 0) {
      _pausedUntil = _clock().add(pauseAfter(_failed));
      await _store.write(_kPausedUntil, _pausedUntil!.toIso8601String());
    }
    notifyListeners();
  }

  Future<void> _resetFailures() async {
    _failed = 0;
    _pausedUntil = null;
    await _store.delete(_kFailed);
    await _store.delete(_kPausedUntil);
  }
}
