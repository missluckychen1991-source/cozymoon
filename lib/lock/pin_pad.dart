import 'package:flutter/material.dart';

import 'lock_controller.dart';

/// Soft dots that fill as she types her PIN.
class PinDots extends StatelessWidget {
  const PinDots({super.key, required this.filled, required this.length});
  final int filled;
  final int length;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < length; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? color : Colors.transparent,
              border: Border.all(color: color, width: 2),
            ),
          ),
      ],
    );
  }
}

/// A round, thumb-friendly number pad. No phone keyboard needed.
class PinPad extends StatelessWidget {
  const PinPad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.extra,
    this.enabled = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;

  /// Bottom-left key, such as the fingerprint button or "Next".
  final Widget? extra;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget key(String d) => _RoundKey(
          key: Key('pin-$d'),
          onTap: enabled ? () => onDigit(d) : null,
          child: Text(d, style: Theme.of(context).textTheme.headlineSmall),
        );
    Widget row(List<Widget> keys) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: keys,
        );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        row([key('1'), key('2'), key('3')]),
        row([key('4'), key('5'), key('6')]),
        row([key('7'), key('8'), key('9')]),
        row([
          SizedBox(width: 72, height: 72, child: Center(child: extra)),
          key('0'),
          _RoundKey(
            key: const Key('pin-back'),
            onTap: enabled ? onBackspace : null,
            plain: true,
            child: const Icon(Icons.backspace_outlined),
          ),
        ]),
      ]),
    );
  }
}

class _RoundKey extends StatelessWidget {
  const _RoundKey(
      {super.key, required this.child, this.onTap, this.plain = false});
  final Widget child;
  final VoidCallback? onTap;
  final bool plain;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Material(
        color:
            plain ? Colors.transparent : scheme.primary.withValues(alpha: 0.10),
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(width: 72, height: 72, child: Center(child: child)),
        ),
      ),
    );
  }
}

/// Choose a PIN, then type it again to be sure.
class PinSetupFlow extends StatefulWidget {
  const PinSetupFlow({
    super.key,
    required this.onDone,
    this.title = 'Choose a PIN',
  });

  final ValueChanged<String> onDone;
  final String title;

  @override
  State<PinSetupFlow> createState() => _PinSetupFlowState();
}

class _PinSetupFlowState extends State<PinSetupFlow> {
  String _entry = '';
  String? _first;
  String? _hint;

  void _digit(String d) {
    if (_entry.length >= maxPinLength) return;
    setState(() {
      _entry += d;
      _hint = null;
    });
    if (_first != null && _entry.length == _first!.length) _next();
  }

  void _back() {
    if (_entry.isEmpty) return;
    setState(() => _entry = _entry.substring(0, _entry.length - 1));
  }

  void _next() {
    if (_first == null) {
      if (_entry.length < minPinLength) return;
      setState(() {
        _first = _entry;
        _entry = '';
      });
      return;
    }
    if (_entry == _first) {
      widget.onDone(_entry);
    } else {
      setState(() {
        _first = null;
        _entry = '';
        _hint = 'Those didn\'t quite match. Let\'s try once more.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final confirming = _first != null;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(confirming ? 'Type it once more' : widget.title,
          key: const Key('pin-setup-title'), style: t.titleLarge),
      const SizedBox(height: 8),
      Text(
        _hint ??
            (confirming
                ? 'Just to be sure.'
                : '$minPinLength to $maxPinLength digits, something only you know.'),
        textAlign: TextAlign.center,
        style: t.bodyMedium,
      ),
      const SizedBox(height: 20),
      PinDots(
        filled: _entry.length,
        length: confirming
            ? _first!.length
            : (_entry.length < minPinLength ? minPinLength : _entry.length),
      ),
      const SizedBox(height: 20),
      PinPad(
        onDigit: _digit,
        onBackspace: _back,
        extra: confirming
            ? null
            : TextButton(
                key: const Key('pin-next'),
                onPressed: _entry.length >= minPinLength ? _next : null,
                child: const Text('Next'),
              ),
      ),
    ]);
  }
}
