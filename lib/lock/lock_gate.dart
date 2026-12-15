import 'package:flutter/material.dart';

import 'lock_controller.dart';
import 'lock_screen.dart';

/// Sits around the whole app. When the lock is on it:
///  - shows the lock screen on open and after time in the background,
///  - hides her data behind a soft cover while the app is in the switcher.
class LockGate extends StatefulWidget {
  const LockGate({
    super.key,
    required this.lock,
    required this.child,
    required this.onEraseAll,
    this.name,
  });

  final LockController lock;
  final Widget child;
  final Future<void> Function() onEraseAll;
  final String? name;

  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  bool _obscured = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lock = widget.lock;
    switch (state) {
      case AppLifecycleState.resumed:
        lock.onResumed();
        setState(() => _obscured = false);
      case AppLifecycleState.inactive:
        setState(() => _obscured = lock.enabled);
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        lock.onBackgrounded();
        setState(() => _obscured = lock.enabled);
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.lock,
      builder: (context, _) {
        final lock = widget.lock;
        final showLock = lock.locked || lock.needsNewPin;
        return Stack(fit: StackFit.expand, children: [
          // Kept alive underneath, but never painted or read aloud while locked.
          Visibility(
            visible: !showLock,
            maintainState: true,
            child: widget.child,
          ),
          if (showLock)
            _OverlayHost(
              child: LockScreen(
                key: const Key('lock-screen'),
                lock: lock,
                name: widget.name,
                onEraseAll: widget.onEraseAll,
              ),
            )
          else if (_obscured)
            const _PrivacyCover(),
        ]);
      },
    );
  }
}

/// Shown in the recent-apps switcher so nobody glimpses her entries.
class _PrivacyCover extends StatelessWidget {
  const _PrivacyCover();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const Key('privacy-cover'),
      color: Theme.of(context).scaffoldBackgroundColor,
      child: const Center(child: Text('🌙', style: TextStyle(fontSize: 64))),
    );
  }
}

/// The lock screen lives above the app's navigator, so it brings its own
/// overlay for text fields.
class _OverlayHost extends StatefulWidget {
  const _OverlayHost({required this.child});
  final Widget child;

  @override
  State<_OverlayHost> createState() => _OverlayHostState();
}

class _OverlayHostState extends State<_OverlayHost> {
  late final OverlayEntry _entry =
      OverlayEntry(builder: (_) => widget.child, opaque: true);

  @override
  void didUpdateWidget(covariant _OverlayHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    _entry.markNeedsBuild();
  }

  @override
  Widget build(BuildContext context) => Overlay(initialEntries: [_entry]);
}
