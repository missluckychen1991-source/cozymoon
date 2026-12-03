import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'lock_controller.dart';
import 'pin_pad.dart';

/// Settings › Privacy lock.
class PrivacyLockScreen extends StatefulWidget {
  const PrivacyLockScreen({super.key, required this.lock});
  final LockController lock;

  @override
  State<PrivacyLockScreen> createState() => _PrivacyLockScreenState();
}

class _PrivacyLockScreenState extends State<PrivacyLockScreen> {
  LockController get lock => widget.lock;

  @override
  void initState() {
    super.initState();
    lock.refreshBiometrics();
  }

  Future<void> _turnOn(BuildContext context) async {
    final nav = Navigator.of(context);
    final pin = await nav.push<String>(MaterialPageRoute(
        builder: (_) => const _PinPage(mode: _PinPageMode.choose)));
    if (pin == null) return;
    final code = await lock.enable(pin);
    if (lock.biometricsAvailable) await lock.setUseBiometrics(true);
    await nav.push(MaterialPageRoute(
        builder: (_) => RecoveryCodePage(code: code, firstTime: true)));
  }

  Future<bool> _confirm(BuildContext context) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => _PinPage(mode: _PinPageMode.verify, lock: lock)));
    return ok == true;
  }

  Future<void> _changePin(BuildContext context) async {
    final nav = Navigator.of(context);
    if (!await _confirm(context)) return;
    final pin = await nav.push<String>(MaterialPageRoute(
        builder: (_) => const _PinPage(mode: _PinPageMode.choose)));
    if (pin == null) return;
    await lock.changePin(pin);
    if (context.mounted) _toast(context, 'New PIN saved 🌙');
  }

  Future<void> _newCode(BuildContext context) async {
    final nav = Navigator.of(context);
    if (!await _confirm(context)) return;
    final code = await lock.newRecoveryCode();
    await nav.push(MaterialPageRoute(
        builder: (_) => RecoveryCodePage(code: code, firstTime: false)));
  }

  Future<void> _turnOff(BuildContext context) async {
    if (!await _confirm(context)) return;
    await lock.disable();
    if (context.mounted) _toast(context, 'Privacy lock is off');
  }

  void _toast(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy lock')),
      body: ListenableBuilder(
        listenable: lock,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              lock.enabled
                  ? '🔒 Your journal, cycle logs and chats are behind your PIN.'
                  : 'Add a PIN so only you can open CozyMoon. Handy if friends '
                      'borrow your phone or it ever goes missing.',
              style: t.bodyLarge,
            ),
            const SizedBox(height: 20),
            if (!lock.enabled)
              FilledButton.icon(
                key: const Key('lock-turn-on'),
                onPressed: () => _turnOn(context),
                icon: const Icon(Icons.lock_outline),
                label: const Text('Turn on PIN lock'),
              )
            else ...[
              SwitchListTile(
                key: const Key('lock-biometrics'),
                contentPadding: EdgeInsets.zero,
                value: lock.useBiometrics,
                onChanged: lock.biometricsAvailable
                    ? (v) => lock.setUseBiometrics(v)
                    : null,
                title: const Text('Unlock with fingerprint or face'),
                subtitle: Text(lock.biometricsAvailable
                    ? 'Your PIN still works too.'
                    : 'Not set up on this phone.'),
              ),
              const SizedBox(height: 8),
              Text('Lock when I leave the app', style: t.titleSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (final d in LockDelay.values)
                  ChoiceChip(
                    label: Text(d.label),
                    selected: lock.delay == d,
                    onSelected: (_) => lock.setDelay(d),
                  ),
              ]),
              const Divider(height: 32),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.pin_outlined),
                title: const Text('Change PIN'),
                onTap: () => _changePin(context),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.key_outlined),
                title: const Text('Get a new recovery code'),
                subtitle: const Text('In case you lost the old one.'),
                onTap: () => _newCode(context),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.nightlight_outlined),
                title: const Text('Lock now'),
                onTap: lock.lockNow,
              ),
              ListTile(
                key: const Key('lock-turn-off'),
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_open_outlined),
                title: const Text('Turn off PIN lock'),
                onTap: () => _turnOff(context),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              'Your PIN never leaves this phone. CozyMoon only keeps a '
              'scrambled version of it in Android\'s secure storage. If you '
              'forget it, you can unlock with your fingerprint or recovery '
              'code and choose a new one.',
              style: t.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

enum _PinPageMode { choose, verify }

class _PinPage extends StatefulWidget {
  const _PinPage({required this.mode, this.lock});
  final _PinPageMode mode;
  final LockController? lock;

  @override
  State<_PinPage> createState() => _PinPageState();
}

class _PinPageState extends State<_PinPage> {
  String _entry = '';
  String? _message;

  void _digit(String d) {
    final lock = widget.lock!;
    if (_entry.length >= lock.pinLength) return;
    setState(() {
      _entry += d;
      _message = null;
    });
    if (_entry.length < lock.pinLength) return;
    if (lock.checkPin(_entry)) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _entry = '';
        _message = 'Hmm, not quite. Take your time.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: widget.mode == _PinPageMode.choose
              ? PinSetupFlow(onDone: (pin) => Navigator.of(context).pop(pin))
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Enter your current PIN', style: t.titleLarge),
                  const SizedBox(height: 24),
                  PinDots(
                      filled: _entry.length, length: widget.lock!.pinLength),
                  SizedBox(
                      height: 40, child: Center(child: Text(_message ?? ''))),
                  PinPad(
                    onDigit: _digit,
                    onBackspace: () => setState(() => _entry = _entry.isEmpty
                        ? ''
                        : _entry.substring(0, _entry.length - 1)),
                  ),
                ]),
        ),
      ),
    );
  }
}

/// Shows her recovery code once, with a gentle nudge to save it.
class RecoveryCodePage extends StatelessWidget {
  const RecoveryCodePage(
      {super.key, required this.code, required this.firstTime});
  final String code;
  final bool firstTime;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(firstTime ? 'Lock is on 🌙' : 'New recovery code')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Your recovery code', style: t.titleMedium),
          const SizedBox(height: 8),
          Text(
            'If you ever forget your PIN, this code lets you back in. Write it '
            'down or keep it in your password manager. It\'s shown only now.',
            style: t.bodyMedium,
          ),
          const SizedBox(height: 20),
          Card(
            color: scheme.primary.withValues(alpha: 0.1),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: SelectableText(
                code,
                key: const Key('recovery-code'),
                textAlign: TextAlign.center,
                style: t.headlineSmall,
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: code));
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Copied')));
              }
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy code'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('recovery-saved'),
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('I\'ve saved it'),
          ),
        ],
      ),
    );
  }
}
