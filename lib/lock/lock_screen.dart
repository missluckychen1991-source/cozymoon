import 'dart:async';

import 'package:flutter/material.dart';

import 'lock_controller.dart';
import 'pin_pad.dart';

enum _Mode { pin, forgot, recovery, erase, newPin }

/// The cozy door in front of her data.
class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    required this.lock,
    required this.onEraseAll,
    this.name,
  });

  final LockController lock;

  /// Wipes every bit of CozyMoon data on this phone, lock included.
  final Future<void> Function() onEraseAll;
  final String? name;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  late _Mode _mode = widget.lock.needsNewPin ? _Mode.newPin : _Mode.pin;
  String _entry = '';
  String? _message;
  bool _busy = false;
  Timer? _ticker;
  final _code = TextEditingController();

  LockController get lock => widget.lock;

  @override
  void initState() {
    super.initState();
    _watchPause();
    if (_mode == _Mode.pin && lock.useBiometrics) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _biometrics());
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _watchPause() {
    _ticker?.cancel();
    if (lock.pauseLeft == Duration.zero) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {});
      if (lock.pauseLeft == Duration.zero) {
        t.cancel();
        setState(() => _message = null);
      }
    });
  }

  String _pauseText() {
    final s = lock.pauseLeft.inSeconds + 1;
    final when = s >= 60 ? '${(s / 60).ceil()} min' : '$s seconds';
    return 'Let\'s take a little breather. You can try again in $when.';
  }

  Future<void> _digit(String d) async {
    if (_busy || _entry.length >= lock.pinLength) return;
    setState(() {
      _entry += d;
      _message = null;
    });
    if (_entry.length < lock.pinLength) return;
    setState(() => _busy = true);
    final result = await lock.unlock(_entry);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _entry = '';
      _message = switch (result) {
        UnlockResult.unlocked => null,
        UnlockResult.wrong => 'Hmm, not quite. Take your time.',
        UnlockResult.coolingDown => _pauseText(),
      };
    });
    if (result == UnlockResult.coolingDown) _watchPause();
  }

  Future<void> _biometrics({bool forgot = false}) async {
    final ok = await lock.unlockWithBiometrics(forgotPin: forgot);
    if (!mounted) return;
    if (ok && forgot) setState(() => _mode = _Mode.newPin);
  }

  Future<void> _recover() async {
    setState(() => _busy = true);
    final result = await lock.unlockWithRecoveryCode(_code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      switch (result) {
        case UnlockResult.unlocked:
          _mode = _Mode.newPin;
          _message = null;
        case UnlockResult.wrong:
          _message = 'That code didn\'t match. Check the words and try again.';
        case UnlockResult.coolingDown:
          _message = _pauseText();
          _watchPause();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cooling = lock.pauseLeft > Duration.zero;
    final body = switch (_mode) {
      _Mode.pin => Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('🌙', style: TextStyle(fontSize: 56)),
          const SizedBox(height: 12),
          Text(
              widget.name == null || widget.name!.isEmpty
                  ? 'Welcome back'
                  : 'Welcome back, ${widget.name}',
              style: t.titleLarge),
          const SizedBox(height: 6),
          Text('Your cozy space is locked. Enter your PIN.',
              style: t.bodyMedium, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          PinDots(filled: _entry.length, length: lock.pinLength),
          SizedBox(
            height: 48,
            child: Center(
              child: Text(cooling ? _pauseText() : (_message ?? ''),
                  key: const Key('lock-message'),
                  textAlign: TextAlign.center,
                  style: t.bodyMedium),
            ),
          ),
          PinPad(
            enabled: !_busy && !cooling,
            onDigit: _digit,
            onBackspace: () => setState(() => _entry =
                _entry.isEmpty ? '' : _entry.substring(0, _entry.length - 1)),
            extra: lock.useBiometrics
                ? IconButton(
                    key: const Key('use-biometrics'),
                    tooltip: 'Use fingerprint or face',
                    iconSize: 32,
                    onPressed: () => _biometrics(),
                    icon: const Icon(Icons.fingerprint),
                  )
                : null,
          ),
          const SizedBox(height: 8),
          TextButton(
            key: const Key('forgot-pin'),
            onPressed: () => setState(() {
              _mode = _Mode.forgot;
              _message = null;
            }),
            child: const Text('Forgot your PIN?'),
          ),
        ]),
      _Mode.forgot => Column(mainAxisSize: MainAxisSize.min, children: [
          Text('No worries, it happens', style: t.titleLarge),
          const SizedBox(height: 8),
          Text('Pick whichever is easiest. You\'ll choose a new PIN after.',
              style: t.bodyMedium, textAlign: TextAlign.center),
          const SizedBox(height: 24),
          if (lock.useBiometrics) ...[
            FilledButton.icon(
              key: const Key('forgot-biometrics'),
              onPressed: () => _biometrics(forgot: true),
              icon: const Icon(Icons.fingerprint),
              label: const Text('Use fingerprint or face'),
            ),
            const SizedBox(height: 12),
          ],
          if (lock.hasRecoveryCode) ...[
            OutlinedButton.icon(
              key: const Key('forgot-recovery'),
              onPressed: () => setState(() => _mode = _Mode.recovery),
              icon: const Icon(Icons.key_outlined),
              label: const Text('Use my recovery code'),
            ),
            const SizedBox(height: 12),
          ],
          TextButton(
            key: const Key('forgot-erase'),
            onPressed: () => setState(() => _mode = _Mode.erase),
            child: const Text('Start fresh on this phone'),
          ),
          TextButton(
            onPressed: () => setState(() => _mode = _Mode.pin),
            child: const Text('Back to PIN'),
          ),
        ]),
      _Mode.recovery => Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Your recovery code', style: t.titleLarge),
          const SizedBox(height: 8),
          Text(
              'The words you saved when you set up the lock, like '
              'maple-cocoa-fern-27.',
              style: t.bodyMedium,
              textAlign: TextAlign.center),
          const SizedBox(height: 20),
          TextField(
            key: const Key('recovery-input'),
            controller: _code,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _recover(),
            decoration: const InputDecoration(hintText: 'word-word-word-00'),
          ),
          const SizedBox(height: 12),
          if (_message != null || cooling)
            Text(cooling ? _pauseText() : _message!,
                textAlign: TextAlign.center, style: t.bodyMedium),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('recovery-submit'),
            onPressed: _busy || cooling ? null : _recover,
            child: const Text('Unlock'),
          ),
          TextButton(
            onPressed: () => setState(() {
              _mode = _Mode.forgot;
              _message = null;
            }),
            child: const Text('Back'),
          ),
        ]),
      _Mode.erase => Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Start fresh?', style: t.titleLarge),
          const SizedBox(height: 8),
          Text(
              'This erases everything CozyMoon keeps on this phone: your '
              'journal, cycle logs, chats and the lock itself. It can\'t be '
              'undone. Anything you backed up to the cloud stays there.',
              style: t.bodyMedium,
              textAlign: TextAlign.center),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('erase-confirm'),
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    await widget.onEraseAll();
                  },
            child: const Text('Erase and start fresh'),
          ),
          TextButton(
            onPressed: () => setState(() => _mode = _Mode.forgot),
            child: const Text('Keep my data'),
          ),
        ]),
      _Mode.newPin => PinSetupFlow(
          key: const Key('new-pin'),
          title: 'Choose a new PIN',
          onDone: (pin) => lock.changePin(pin),
        ),
    };
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: body,
            ),
          ),
        ),
      ),
    );
  }
}
