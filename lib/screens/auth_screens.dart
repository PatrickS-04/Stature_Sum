import 'dart:async';

import 'package:flutter/material.dart';

import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/pin_widgets.dart';

Widget _logo(double height) => Image.asset(
      'assets/stature_sum_logo.png',
      height: height,
      errorBuilder: (_, __, ___) =>
          Icon(Icons.savings, size: height * 0.5, color: AppColors.gold),
    );

// ------------------------------------------------- one-time upgrade sign-in

/// Shown once to people who used the original version. They prove who they
/// are with their old details, then move to a PIN. Balances are already
/// carried over by this point.
class LegacySignInScreen extends StatefulWidget {
  const LegacySignInScreen({super.key});

  @override
  State<LegacySignInScreen> createState() => _LegacySignInScreenState();
}

class _LegacySignInScreenState extends State<LegacySignInScreen> {
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _email = TextEditingController();
  bool _obscure = true;
  bool _useEmail = false;
  bool _busy = false;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final state = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final ok = _useEmail
        ? await state.verifyLegacyEmail(_email.text)
        : await state.verifyLegacyLogin(_user.text, _pass.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      state.finishLegacySignIn();
    } else {
      showAppSnack(
        messenger,
        _useEmail
            ? 'That email doesn\'t match the one you registered with.'
            : 'Incorrect username or password.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(child: _logo(140)),
                    const SizedBox(height: 8),
                    const Text(
                      'Stature Sum has been upgraded',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Your balances are already carried over. Sign in one last time with your old details, then you\'ll switch to a quicker PIN.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70),
                    ),
                    const SizedBox(height: 24),
                    if (!_useEmail) ...[
                      TextField(
                        controller: _user,
                        style: const TextStyle(color: Colors.white),
                        decoration: fieldDecoration('Username'),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _pass,
                        obscureText: _obscure,
                        style: const TextStyle(color: Colors.white),
                        decoration: fieldDecoration(
                          'Password',
                          suffixIcon: IconButton(
                            icon: Icon(
                                _obscure
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                                color: Colors.white70),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                      ),
                    ] else
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(color: Colors.white),
                        decoration: fieldDecoration('Registered email'),
                      ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: _busy ? null : _continue,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                      child: const Text('Continue',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _useEmail = !_useEmail),
                      child: Text(
                        _useEmail
                            ? 'Use username and password instead'
                            : 'Forgot your password? Confirm your email instead',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ setup

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late final TextEditingController _name;
  bool _pinStep = false;
  String? _nameError;

  @override
  void initState() {
    super.initState();
    final state = AppScope.read(context);
    _name = TextEditingController(
        text: state.name.isNotEmpty ? state.name : state.legacyName);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _next() {
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = 'Please enter your name');
      return;
    }
    setState(() {
      _nameError = null;
      _pinStep = true;
    });
  }

  Future<void> _finish(String? pin) async {
    await AppScope.read(context)
        .completeSetup(displayName: _name.text, pin: pin);
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: _pinStep ? _pinPage() : _namePage(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _namePage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: _logo(150)),
        const Text(
          'Welcome to Stature Sum',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        const SizedBox(height: 10),
        const Text(
          'Track your total wealth and where it sits. Everything stays on this device.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 28),
        TextField(
          controller: _name,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(color: Colors.white),
          decoration:
              fieldDecoration('What should we call you?').copyWith(errorText: _nameError),
          onSubmitted: (_) => _next(),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _next,
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
          child: const Text('Continue',
              style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _pinPage() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.lock_outline, color: AppColors.gold, size: 40),
        const SizedBox(height: 10),
        const Text(
          'Protect your balances',
          style: TextStyle(
              fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        const SizedBox(height: 6),
        const Text(
          'A PIN keeps your numbers private if someone picks up your phone.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 22),
        PinCreateFlow(onDone: _finish),
        TextButton(
          onPressed: () => _finish(null),
          child: const Text('Skip for now',
              style: TextStyle(color: Colors.white70)),
        ),
        const Text(
          'You can turn on App lock any time in Settings.',
          style: TextStyle(color: Colors.white38, fontSize: 12),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------------- lock

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String? _error;
  int _tick = 0;
  Duration _wait = Duration.zero;
  Timer? _timer;

  bool _bioBusy = false;

  @override
  void initState() {
    super.initState();
    _loadWait();
    // Offer the fingerprint prompt straight away if it's switched on.
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (mounted) _tryBiometric();
    });
  }

  Future<void> _tryBiometric() async {
    final state = AppScope.read(context);
    if (!state.biometricEnabled || _bioBusy) return;
    _bioBusy = true;
    final ok = await state.authenticateBiometric('Unlock Stature Sum');
    _bioBusy = false;
    if (ok && mounted) await state.unlockWithBiometric();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadWait() async {
    final left = await AppScope.read(context).pinLockRemaining();
    if (!mounted) return;
    if (left > Duration.zero) _startCountdown(left);
  }

  void _startCountdown(Duration d) {
    _timer?.cancel();
    setState(() => _wait = d);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      final next = _wait - const Duration(seconds: 1);
      if (next <= Duration.zero) {
        t.cancel();
        setState(() {
          _wait = Duration.zero;
          _error = null;
        });
      } else {
        setState(() => _wait = next);
      }
    });
  }

  String _mmss(Duration d) {
    final m = d.inMinutes;
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _submit(String pin) async {
    final result = await AppScope.read(context).verifyPin(pin);
    if (!mounted) return;
    switch (result.status) {
      case PinStatus.ok:
        break;
      case PinStatus.wrong:
        setState(() {
          _error = 'Wrong PIN. ${result.attemptsLeft} attempts left.';
          _tick++;
        });
        break;
      case PinStatus.lockedOut:
        setState(() => _tick++);
        _startCountdown(result.wait ?? const Duration(seconds: 30));
        break;
    }
  }

  Future<void> _forgot() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.charcoal,
        title: const Text('Forgot your PIN?'),
        content: const Text(
          'Your PIN can\'t be recovered. The only way back in is to erase the app\'s data on this device, then restore it from a backup if you made one.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Erase everything',
                style: TextStyle(color: AppColors.negative)),
          ),
        ],
      ),
    );
    if (go == true && mounted) {
      await AppScope.read(context).resetAll();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final locked = _wait > Duration.zero;
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _logo(120),
                  Text(
                    state.name.isEmpty
                        ? 'Welcome back'
                        : 'Welcome back, ${state.name}',
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    locked
                        ? 'Too many attempts. Try again in ${_mmss(_wait)}'
                        : 'Enter your PIN to continue',
                    style: TextStyle(
                        color: locked ? AppColors.warning : Colors.white70),
                  ),
                  const SizedBox(height: 18),
                  PinEntry(
                    onSubmit: _submit,
                    errorText: locked ? null : _error,
                    errorTick: _tick,
                    enabled: !locked,
                  ),
                  if (state.biometricEnabled)
                    TextButton.icon(
                      onPressed: _tryBiometric,
                      icon: const Icon(Icons.fingerprint,
                          color: AppColors.gold, size: 28),
                      label: const Text('Use fingerprint',
                          style: TextStyle(color: AppColors.gold)),
                    ),
                  TextButton(
                    onPressed: _forgot,
                    child: const Text('Forgot PIN?',
                        style: TextStyle(color: Colors.white60)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
