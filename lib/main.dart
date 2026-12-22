import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'app_state.dart';
import 'cycle/cloud_sync.dart';
import 'cycle/cycle_store.dart';
import 'cycle/notification_service.dart';
import 'lock/lock_gate.dart';
import 'rituals/ritual_controller.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    // Works once android/app/google-services.json is added (see README).
    // The web test preview runs without Firebase, using offline replies.
    if (!kIsWeb) await Firebase.initializeApp();
  } catch (_) {
    // No Firebase yet: the friend uses warm offline replies.
  }
  final state = AppState(
    cycleTracker: CycleController(
      cloud: FirestoreCycleCloud(),
      reminders: LocalReminderScheduler(),
    ),
    rituals: RitualController(reminders: LocalReminderScheduler.rituals()),
  );
  await state.load();
  runApp(CozyMoonApp(state: state));
}

class CozyMoonApp extends StatelessWidget {
  const CozyMoonApp({super.key, required this.state});
  final AppState state;

  /// The optional PIN lock sits over every screen.
  Widget _locked(Widget child) => LockGate(
        lock: state.lock,
        name: state.profile.displayName,
        // Forgot her PIN: the lock screen promises the cloud backup stays.
        onEraseAll: () => state.reset(keepBackup: true),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) => MaterialApp(
          title: 'CozyMoon',
          debugShowCheckedModeBanner: false,
          theme: cozyDayTheme,
          darkTheme: cozyNightTheme,
          themeMode: state.nightMode ? ThemeMode.dark : ThemeMode.light,
          // On a wide screen (the web preview on a computer), show a phone-sized app.
          builder: (context, child) => LayoutBuilder(
            builder: (context, c) => c.maxWidth <= 600
                ? _locked(child!)
                : ColoredBox(
                    color: const Color(0xFFEDE3D6),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: ClipRect(child: _locked(child!)),
                      ),
                    ),
                  ),
          ),
          home: state.profile.onboarded
              ? const HomeShell()
              : const OnboardingScreen(),
        ),
      ),
    );
  }
}
