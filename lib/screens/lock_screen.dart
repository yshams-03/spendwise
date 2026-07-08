import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../security/auth_service.dart';
import '../utils/haptics.dart';
import '../widgets/auth_scaffold.dart';
import '../widgets/pin_numpad.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.authService});

  final AuthService authService;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  String _pin = '';
  bool _shake = false;
  bool _errorFlash = false;
  String? _error;
  bool _loading = false;
  bool _biometricEnabled = false;
  bool _biometricLocked = false;
  bool _useFace = false;

  @override
  void initState() {
    super.initState();
    widget.authService.addListener(_onAuthChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => _initBiometric());
    _checkWipeNotice();
  }

  @override
  void dispose() {
    widget.authService.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (widget.authService.wipeRequested) _showWipeDialog();
    if (mounted) setState(() {});
  }

  Future<void> _checkWipeNotice() async {
    if (widget.authService.wipeRequested) {
      await Future<void>.delayed(Duration.zero);
      if (mounted) _showWipeDialog();
    }
  }

  Future<void> _showWipeDialog() async {
    final l10n = AppLocalizations.of(context)!;
    widget.authService.wipeRequested = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.security),
        content: Text(l10n.pinWipeWarning),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
  }

  Future<void> _initBiometric() async {
    final enabled = await widget.authService.isBiometricUnlockEnabled();
    final useFace = await widget.authService.hasFaceBiometric();
    if (!mounted) return;
    setState(() {
      _biometricEnabled = enabled;
      _useFace = useFace;
    });
    if (enabled && !_biometricLocked) {
      await _attemptBiometricUnlock();
    }
  }

  void _onDigit(String digit) {
    if (_loading || _pin.length >= 6) return;
    setState(() {
      _shake = false;
      _error = null;
      _pin += digit;
    });
    if (_pin.length == 6) {
      AppHaptics.pinComplete();
      Future.microtask(_submitPin);
    }
  }

  void _onBackspace() {
    if (_loading || _pin.isEmpty) return;
    setState(() {
      _shake = false;
      _error = null;
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  void _onClear() {
    if (_loading) return;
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

  String? _biometricErrorMessage(AppLocalizations l10n) {
    switch (widget.authService.lastBiometricError) {
      case BiometricUnlockError.notRecognized:
        return l10n.biometricNotRecognized;
      case BiometricUnlockError.lockedOut:
        return l10n.biometricLockedOut;
      case BiometricUnlockError.notAvailable:
      case BiometricUnlockError.noPassphrase:
        return l10n.biometricNotAvailable;
      case BiometricUnlockError.none:
        return null;
    }
  }

  Future<void> _attemptBiometricUnlock() async {
    if (_biometricLocked || !_biometricEnabled) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    final success = await widget.authService.unlockWithBiometric();
    if (!mounted) return;

    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _loading = false;
      if (!success) {
        final message = _biometricErrorMessage(l10n);
        if (message != null) _error = message;
        if (widget.authService.biometricFailsRemaining <= 0 ||
            widget.authService.lastBiometricError ==
                BiometricUnlockError.lockedOut) {
          _biometricLocked = true;
        }
      }
    });
  }

  Future<void> _submitPin() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _loading = true;
      _error = null;
    });

    final ok = await widget.authService.verifyPin(_pin);
    if (!mounted) return;

    if (!ok) {
      AppHaptics.heavyTap();
      await _flashError();
    }

    setState(() {
      _loading = false;
      if (!ok) {
        _shake = true;
        final remaining = widget.authService.lockAttemptsRemaining;
        _error = remaining > 0
            ? '${l10n.wrongPin} ($remaining left)'
            : l10n.pinWipeWarning;
        _pin = '';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final biometricLabel = _useFace ? l10n.useFaceId : l10n.useFingerprint;

    Widget? biometric;
    if (_biometricEnabled && !_biometricLocked) {
      biometric = _PulsingBiometricButton(
        useFace: _useFace,
        label: biometricLabel,
        onPressed: _loading ? null : _attemptBiometricUnlock,
      );
    }

    return AuthScaffold(
      icon: Icons.shield_outlined,
      title: l10n.enterPin,
      subtitle: null,
      pinLength: 6,
      filledDots: _pin.length,
      shake: _shake,
      error: _error,
      loading: _loading,
      errorFlash: _errorFlash,
      biometric: biometric,
      numpad: PinNumpad(
        lightStyle: true,
        onDigit: _onDigit,
        onBackspace: _onBackspace,
        onClear: _onClear,
      ),
    );
  }
}

class _PulsingBiometricButton extends StatefulWidget {
  const _PulsingBiometricButton({
    required this.useFace,
    required this.label,
    required this.onPressed,
  });

  final bool useFace;
  final String label;
  final VoidCallback? onPressed;

  @override
  State<_PulsingBiometricButton> createState() => _PulsingBiometricButtonState();
}

class _PulsingBiometricButtonState extends State<_PulsingBiometricButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Opacity(
          opacity: 0.6 + _controller.value * 0.4,
          child: child,
        );
      },
      child: TextButton.icon(
        onPressed: widget.onPressed,
        style: TextButton.styleFrom(foregroundColor: Colors.white),
        icon: Icon(
          widget.useFace ? Icons.face : Icons.fingerprint,
          size: 32,
        ),
        label: Text(widget.label),
      ),
    );
  }
}
