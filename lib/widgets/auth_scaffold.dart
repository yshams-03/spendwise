import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/pin_numpad.dart';

/// Auth screen shell with full-screen gradient background.
class AuthScaffold extends StatefulWidget {
  const AuthScaffold({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.pinLength,
    required this.filledDots,
    required this.shake,
    this.error,
    this.loading = false,
    this.biometric,
    required this.numpad,
    this.errorFlash = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final int pinLength;
  final int filledDots;
  final bool shake;
  final String? error;
  final bool loading;
  final Widget? biometric;
  final Widget numpad;
  final bool errorFlash;

  @override
  State<AuthScaffold> createState() => _AuthScaffoldState();
}

class _AuthScaffoldState extends State<AuthScaffold>
    with SingleTickerProviderStateMixin {
  late AnimationController _gradientController;

  @override
  void initState() {
    super.initState();
    _gradientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
      value: 0.35,
    );
  }

  @override
  void dispose() {
    _gradientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.tealDark,
      resizeToAvoidBottomInset: false,
      body: AnimatedBuilder(
        animation: _gradientController,
        builder: (context, child) {
          final t = _gradientController.value;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-1 + t * 2, -1),
                end: Alignment(1 - t * 2, 1),
                colors: const [
                  AppColors.tealDark,
                  AppColors.teal,
                  AppColors.tealLight,
                ],
              ),
            ),
            child: child,
          );
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 50),
          width: double.infinity,
          height: double.infinity,
          color: widget.errorFlash
              ? AppColors.error.withValues(alpha: 0.15)
              : Colors.transparent,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final compact = constraints.maxHeight < 640;
                  final header = <Widget>[
                    SizedBox(height: compact ? AppSpacing.md : AppSpacing.xl),
                    Icon(
                      widget.icon,
                      size: compact ? 52 : 64,
                      color: Colors.white.withValues(alpha: 0.95),
                      semanticLabel: widget.title,
                    ),
                    SizedBox(height: compact ? AppSpacing.md : AppSpacing.lg),
                    Text(
                      widget.title,
                      style:
                          Theme.of(context).textTheme.displayMedium?.copyWith(
                                color: Colors.white,
                                fontSize: compact ? 22 : null,
                              ),
                      textAlign: TextAlign.center,
                    ),
                    if (widget.subtitle != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        widget.subtitle!,
                        style:
                            Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    SizedBox(height: compact ? AppSpacing.lg : AppSpacing.xl),
                    Semantics(
                      label:
                          'PIN entry, ${widget.filledDots} of ${widget.pinLength} digits entered',
                      child: ExcludeSemantics(
                        child: PinDots(
                          length: widget.pinLength,
                          filled: widget.filledDots,
                          shake: widget.shake,
                          dotColor: Colors.white,
                          activeDotColor: AppColors.amber,
                        ),
                      ),
                    ),
                    if (widget.error != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        widget.error!,
                        style: const TextStyle(color: AppColors.amberLight),
                        textAlign: TextAlign.center,
                      ),
                    ],
                    if (widget.loading)
                      const Padding(
                        padding: EdgeInsets.only(top: AppSpacing.md),
                        child: Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      ),
                    if (widget.biometric != null) ...[
                      const SizedBox(height: AppSpacing.md),
                      widget.biometric!,
                    ],
                  ];

                  if (compact) {
                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ...header,
                          const SizedBox(height: AppSpacing.xl),
                          widget.numpad,
                          const SizedBox(height: AppSpacing.lg),
                        ],
                      ),
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...header,
                      const Spacer(),
                      widget.numpad,
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
