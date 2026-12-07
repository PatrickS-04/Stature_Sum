import 'package:flutter/material.dart';

import 'screens/auth_screens.dart';
import 'screens/main_shell.dart';
import 'services/app_state.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StatureSumApp());
}

class StatureSumApp extends StatefulWidget {
  const StatureSumApp({super.key});

  @override
  State<StatureSumApp> createState() => _StatureSumAppState();
}

class _StatureSumAppState extends State<StatureSumApp>
    with WidgetsBindingObserver {
  final AppState _state = AppState();
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state.init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _state.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.paused ||
        lifecycle == AppLifecycleState.hidden) {
      _state.onBackgrounded();
    } else if (lifecycle == AppLifecycleState.resumed) {
      final locked = _state.onResumed();
      if (locked) {
        // Close any open sheets or dialogs so nothing sensitive stays visible.
        _navKey.currentState?.popUntil((route) => route.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: MaterialApp(
        title: 'Stature Sum',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navKey,
        theme: buildAppTheme(),
        home: const _Gate(),
      ),
    );
  }
}

class _Gate extends StatelessWidget {
  const _Gate();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final Widget page;
    switch (state.phase) {
      case AppPhase.loading:
        page = const _Splash();
        break;
      case AppPhase.error:
        page = _ErrorPage(state: state);
        break;
      case AppPhase.legacySignIn:
        page = const LegacySignInScreen();
        break;
      case AppPhase.setup:
        page = const SetupScreen();
        break;
      case AppPhase.locked:
        page = const LockScreen();
        break;
      case AppPhase.ready:
        page = const MainShell();
        break;
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: KeyedSubtree(key: ValueKey(state.phase), child: page),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Center(
        child: Image.asset(
          'assets/stature_sum_logo.png',
          height: 160,
          errorBuilder: (_, __, ___) =>
              const CircularProgressIndicator(color: AppColors.gold),
        ),
      ),
    );
  }
}

class _ErrorPage extends StatelessWidget {
  const _ErrorPage({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline,
                    color: AppColors.warning, size: 48),
                const SizedBox(height: 14),
                const Text('We couldn\'t open your data',
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  state.storageError ?? '',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Nothing has been changed or deleted. Try again, and if it keeps happening, check that the browser or device allows this app to store data.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white60),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: state.retryInit,
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
