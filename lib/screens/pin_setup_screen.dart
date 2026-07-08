import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../services/error_logger.dart';
import '../security/auth_service.dart';
import '../utils/haptics.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/pin_numpad.dart';

class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key, required this.authService});

  final AuthService authService;

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  String _pin = '';
  String _firstPin = '';
  bool _confirming = false;
  bool _shake = false;
  bool _errorFlash = false;
  String? _error;
  bool _busy = false;

  void _onDigit(String digit) {
    if (_busy) return;
    final next = _pin + digit;
    if (next.length > 6) return;

    setState(() {
      _shake = false;
      _error = null;
      _pin = next;
    });

    if (next.length == 6) {
      AppHaptics.pinComplete();
      Future.microtask(() => _onPinComplete(next));
    }
  }

  void _onBackspace() {
    if (_busy || _pin.isEmpty) return;
    setState(() {
      _shake = false;
      _error = null;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  void _onClear() {
    if (_busy) return;
    setState(() {
      _shake = false;
      _error = null;
      _pin = '';
    });
  }

  Future<void> _flashError() async {
    setState(() => _errorFlash = true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (mounted) setState(() => _errorFlash = false);
  }

  Future<void> _onPinComplete(String completedPin) async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;

    if (!_confirming) {
      setState(() {
        _firstPin = completedPin;
        _pin = '';
        _confirming = true;
      });
      return;
    }

    if (completedPin != _firstPin) {
      AppHaptics.heavyTap();
      await _flashError();
      setState(() {
        _shake = true;
        _error = l10n.pinMismatch;
        _pin = '';
        _firstPin = '';
        _confirming = false;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    try {
      await widget.authService.setupPin(completedPin);
    } catch (e, stack) {
      await ErrorLogger.instance.log(e, stack);
      if (!mounted) return;
      await _flashError();
      setState(() {
        _shake = true;
        _error = 'Setup failed. Please try again.';
        _pin = '';
        _firstPin = '';
        _confirming = false;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return AuthScaffold(
      icon: Icons.lock_outline,
      title: _confirming ? l10n.confirmPin : l10n.createPin,
      subtitle: _busy
          ? 'Securing your data…'
          : (_confirming
              ? 'Re-enter your PIN to confirm'
              : l10n.privacyNote),
      pinLength: 6,
      filledDots: _pin.length,
      shake: _shake,
      error: _error,
      loading: _busy,
      errorFlash: _errorFlash,
      numpad: IgnorePointer(
        ignoring: _busy,
        child: Opacity(
          opacity: _busy ? 0.5 : 1,
          child: PinNumpad(
            lightStyle: true,
            onDigit: _onDigit,
            onBackspace: _onBackspace,
            onClear: _onClear,
          ),
        ),
      ),
    );
  }
}
