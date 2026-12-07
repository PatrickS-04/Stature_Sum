import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/app_state.dart';
import '../theme/app_theme.dart';

/// Six dots plus a number pad. Also accepts the keyboard on desktop / web.
class PinEntry extends StatefulWidget {
  const PinEntry({
    super.key,
    required this.onSubmit,
    this.errorText,
    this.errorTick = 0,
    this.enabled = true,
  });

  /// Called once all digits are entered. The pad clears when it returns.
  final Future<void> Function(String pin) onSubmit;
  final String? errorText;

  /// Increase this to make the dots shake (wrong PIN).
  final int errorTick;
  final bool enabled;

  @override
  State<PinEntry> createState() => _PinEntryState();
}

class _PinEntryState extends State<PinEntry>
    with SingleTickerProviderStateMixin {
  String _pin = '';
  bool _busy = false;
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  @override
  void didUpdateWidget(covariant PinEntry oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.errorTick != oldWidget.errorTick && widget.errorTick > 0) {
      _shake.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  Future<void> _digit(String d) async {
    if (!widget.enabled || _busy || _pin.length >= kPinLength) return;
    setState(() => _pin += d);
    if (_pin.length == kPinLength) {
      _busy = true;
      final entered = _pin;
      await Future<void>.delayed(const Duration(milliseconds: 120));
      await widget.onSubmit(entered);
      if (!mounted) return;
      setState(() {
        _pin = '';
        _busy = false;
      });
    }
  }

  void _backspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _backspace();
      return KeyEventResult.handled;
    }
    final label = event.logicalKey.keyLabel;
    if (label.length == 1 && '0123456789'.contains(label)) {
      _digit(label);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: _shake,
            builder: (context, child) {
              final dx = math.sin(_shake.value * math.pi * 6) *
                  12 *
                  (1 - _shake.value);
              return Transform.translate(offset: Offset(dx, 0), child: child);
            },
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(kPinLength, (i) {
                final filled = i < _pin.length;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  margin: const EdgeInsets.symmetric(horizontal: 8),
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? AppColors.gold : Colors.transparent,
                    border: Border.all(
                      color: filled ? AppColors.gold : Colors.white54,
                      width: 1.5,
                    ),
                  ),
                );
              }),
            ),
          ),
          SizedBox(
            height: 40,
            child: Center(
              child: Text(
                widget.errorText ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.negative, fontSize: 13),
              ),
            ),
          ),
          for (final row in const [
            ['1', '2', '3'],
            ['4', '5', '6'],
            ['7', '8', '9'],
            ['', '0', '<'],
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [for (final k in row) _key(k)],
              ),
            ),
        ],
      ),
    );
  }

  Widget _key(String k) {
    const size = 68.0;
    final margin = const EdgeInsets.symmetric(horizontal: 9);
    if (k.isEmpty) return SizedBox(width: size + 18);
    final isBack = k == '<';
    return Container(
      margin: margin,
      width: size,
      height: size,
      child: Material(
        color: Colors.white.withValues(alpha: isBack ? 0.0 : 0.08),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: widget.enabled
              ? () => isBack ? _backspace() : _digit(k)
              : null,
          child: Center(
            child: isBack
                ? const Icon(Icons.backspace_outlined, color: Colors.white70)
                : Text(
                    k,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Two-step "enter PIN, then confirm it".
class PinCreateFlow extends StatefulWidget {
  const PinCreateFlow({super.key, required this.onDone});
  final ValueChanged<String> onDone;

  @override
  State<PinCreateFlow> createState() => _PinCreateFlowState();
}

class _PinCreateFlowState extends State<PinCreateFlow> {
  String? _first;
  String? _error;
  int _tick = 0;

  bool _isWeak(String pin) {
    if (pin.split('').toSet().length == 1) return true;
    const asc = '0123456789';
    const desc = '9876543210';
    return asc.contains(pin) || desc.contains(pin);
  }

  Future<void> _submit(String pin) async {
    if (_first == null) {
      if (_isWeak(pin)) {
        setState(() {
          _error = 'Too easy to guess. Avoid repeats like 111111 or 123456.';
          _tick++;
        });
        return;
      }
      setState(() {
        _first = pin;
        _error = null;
      });
    } else if (_first == pin) {
      widget.onDone(pin);
    } else {
      setState(() {
        _first = null;
        _error = 'The PINs didn\'t match. Start again.';
        _tick++;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _first == null ? 'Create a 6-digit PIN' : 'Confirm your PIN',
          style: const TextStyle(
              fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
        ),
        const SizedBox(height: 20),
        PinEntry(onSubmit: _submit, errorText: _error, errorTick: _tick),
      ],
    );
  }
}

/// Full-screen page that returns the new PIN (or null if the user backs out).
class PinCreatePage extends StatelessWidget {
  const PinCreatePage({super.key, this.title = 'App lock'});
  final String title;

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(title),
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: PinCreateFlow(
                onDone: (pin) => Navigator.of(context).pop(pin),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks for the current PIN. Pops with true when it is correct.
class PinVerifyPage extends StatefulWidget {
  const PinVerifyPage({super.key, this.title = 'Enter your PIN'});
  final String title;

  @override
  State<PinVerifyPage> createState() => _PinVerifyPageState();
}

class _PinVerifyPageState extends State<PinVerifyPage> {
  String? _error;
  int _tick = 0;

  Future<void> _submit(String pin) async {
    final state = AppScope.read(context);
    final result = await state.verifyPin(pin, unlock: false);
    if (!mounted) return;
    switch (result.status) {
      case PinStatus.ok:
        Navigator.of(context).pop(true);
        break;
      case PinStatus.wrong:
        setState(() {
          _error = 'Wrong PIN. ${result.attemptsLeft} attempts left.';
          _tick++;
        });
        break;
      case PinStatus.lockedOut:
        setState(() {
          _error =
              'Too many attempts. Try again in ${result.wait?.inSeconds ?? 30}s.';
          _tick++;
        });
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(widget.title),
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: PinEntry(
                onSubmit: _submit,
                errorText: _error,
                errorTick: _tick,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Convenience: true if the user proved they know the PIN.
Future<bool> requirePin(BuildContext context, {String title = 'Enter your PIN'}) async {
  final ok = await Navigator.of(context).push<bool>(
    MaterialPageRoute(builder: (_) => PinVerifyPage(title: title)),
  );
  return ok == true;
}
