import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/app_state.dart';
import '../../core/theme.dart';
import '../../widgets/bits.dart';

enum PinMode { unlock, create, verify }

/// Four-digit PIN pad used to unlock the app, set a PIN, or confirm a
/// sensitive change. `create` and `verify` pop with `true` on success.
class PinScreen extends StatefulWidget {
  const PinScreen.unlock({super.key}) : mode = PinMode.unlock;
  const PinScreen.create({super.key}) : mode = PinMode.create;
  const PinScreen.verify({super.key}) : mode = PinMode.verify;

  final PinMode mode;

  static Future<bool> ask(BuildContext context, PinMode mode) async {
    final ok = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => mode == PinMode.create
            ? const PinScreen.create()
            : const PinScreen.verify(),
      ),
    );
    return ok ?? false;
  }

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  static const _len = 4;
  static const _maxTries = 5;

  String _entry = '';
  String? _first; // create mode: first entry awaiting confirmation
  String? _error;
  int _fails = 0;
  DateTime? _waitUntil;
  Timer? _tick;

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  bool get _waiting =>
      _waitUntil != null && DateTime.now().isBefore(_waitUntil!);

  String get _title => switch (widget.mode) {
    PinMode.unlock => 'Enter your PIN',
    PinMode.verify => 'Confirm with your PIN',
    PinMode.create =>
      _first == null ? 'Choose a 4-digit PIN' : 'Enter it again',
  };

  void _tap(String d) {
    if (_waiting || _entry.length >= _len) return;
    HapticFeedback.selectionClick();
    setState(() {
      _entry += d;
      _error = null;
    });
    if (_entry.length == _len) {
      Future.delayed(const Duration(milliseconds: 120), _submit);
    }
  }

  void _delete() {
    if (_entry.isEmpty) return;
    setState(() => _entry = _entry.substring(0, _entry.length - 1));
  }

  Future<void> _submit() async {
    final s = AppScope.read(context);
    final pin = _entry;
    switch (widget.mode) {
      case PinMode.create:
        if (_first == null) {
          setState(() {
            _first = pin;
            _entry = '';
          });
        } else if (_first == pin) {
          await s.setPin(pin);
          if (mounted) Navigator.of(context).pop(true);
        } else {
          setState(() {
            _first = null;
            _entry = '';
            _error = 'PINs didn’t match. Start again.';
          });
        }
      case PinMode.unlock:
      case PinMode.verify:
        if (s.checkPin(pin)) {
          if (widget.mode == PinMode.unlock) {
            s.unlock();
          } else {
            Navigator.of(context).pop(true);
          }
          return;
        }
        HapticFeedback.heavyImpact();
        _fails++;
        setState(() {
          _entry = '';
          _error = 'Wrong PIN';
        });
        if (_fails >= _maxTries) {
          _fails = 0;
          _waitUntil = DateTime.now().add(const Duration(seconds: 30));
          _tick = Timer.periodic(const Duration(seconds: 1), (t) {
            if (!_waiting) t.cancel();
            if (mounted) setState(() {});
          });
        }
    }
  }

  Future<void> _forgot() async {
    final s = AppScope.read(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forgot your PIN?'),
        content: const Text(
          'The only way back in is to reset LeDark. This clears your PIN, My List and preferences on this phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Reset LeDark',
              style: TextStyle(color: Palette.blood),
            ),
          ),
        ],
      ),
    );
    if (yes == true) await s.reset();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final wait = _waiting
        ? _waitUntil!.difference(DateTime.now()).inSeconds + 1
        : 0;

    return Scaffold(
      appBar: widget.mode == PinMode.unlock
          ? null
          : AppBar(leading: const CloseButton()),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(),
            if (widget.mode == PinMode.unlock) ...[
              const Wordmark(size: 32),
              const SizedBox(height: 36),
            ],
            const Icon(
              Icons.lock_outline_rounded,
              color: Palette.blood,
              size: 30,
            ),
            const SizedBox(height: 16),
            Text(_title, style: t.titleLarge),
            const SizedBox(height: 24),
            Semantics(
              label: '${_entry.length} of $_len digits entered',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < _len; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < _entry.length
                            ? Palette.blood
                            : Colors.transparent,
                        border: Border.all(
                          color: i < _entry.length
                              ? Palette.blood
                              : Palette.faint,
                          width: 2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: 40,
              child: Center(
                child: Text(
                  _waiting ? 'Too many tries. Wait ${wait}s.' : (_error ?? ''),
                  style: const TextStyle(
                    color: Color(0xFFFF6B6B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const Spacer(),
            _Pad(onDigit: _tap, onDelete: _delete),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: widget.mode == PinMode.unlock
                  ? TextButton(
                      onPressed: _forgot,
                      child: const Text(
                        'Forgot PIN?',
                        style: TextStyle(color: Palette.muted),
                      ),
                    )
                  : null,
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _Pad extends StatelessWidget {
  const _Pad({required this.onDigit, required this.onDelete});
  final void Function(String) onDigit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    Widget key(String d) => _Key(
      onTap: () => onDigit(d),
      label: d,
      child: Text(
        d,
        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
      ),
    );
    return Column(
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [for (final d in row) key(d)],
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 96, height: 76),
            key('0'),
            _Key(
              onTap: onDelete,
              label: 'Delete',
              child: const Icon(Icons.backspace_outlined, color: Palette.muted),
            ),
          ],
        ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.onTap, required this.child, required this.label});
  final VoidCallback onTap;
  final Widget child;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: Material(
          color: Palette.surface,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 76, height: 64, child: Center(child: child)),
          ),
        ),
      ),
    );
  }
}
