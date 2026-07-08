import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/haptics.dart';
import 'scale_tap.dart';

/// On-screen numeric keypad for PIN entry (no system keyboard).
class PinNumpad extends StatelessWidget {
  const PinNumpad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.onClear,
    this.lightStyle = false,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onClear;
  final bool lightStyle;

  @override
  Widget build(BuildContext context) {
    final keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', 'C', '0', '⌫'];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.4,
      ),
      itemCount: keys.length,
      itemBuilder: (context, index) {
        final key = keys[index];
        return _NumpadKey(
          label: key,
          lightStyle: lightStyle,
          onTap: () {
            AppHaptics.pinDigit();
            if (key == '⌫') {
              onBackspace();
            } else if (key == 'C') {
              onClear?.call();
            } else {
              onDigit(key);
            }
          },
          onLongPress: key == '⌫'
              ? () {
                  AppHaptics.mediumTap();
                  onClear?.call();
                }
              : null,
        );
      },
    );
  }
}

class _NumpadKey extends StatelessWidget {
  const _NumpadKey({
    required this.label,
    required this.onTap,
    this.onLongPress,
    this.lightStyle = false,
  });

  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool lightStyle;

  @override
  Widget build(BuildContext context) {
    final bg = lightStyle
        ? Colors.white.withValues(alpha: 0.15)
        : Theme.of(context).colorScheme.surfaceContainerHighest;
    final fg = lightStyle ? Colors.white : Theme.of(context).colorScheme.onSurface;

    return ScaleTap(
      onTap: onTap,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(AppShapes.buttonRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppShapes.buttonRadius),
          onLongPress: onLongPress,
          child: Center(
            child: Text(
              label,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: fg),
            ),
          ),
        ),
      ),
    );
  }
}

/// PIN dot indicators with optional shake on error.
class PinDots extends StatefulWidget {
  const PinDots({
    super.key,
    required this.length,
    required this.filled,
    this.shake = false,
    this.dotColor,
    this.activeDotColor,
  });

  final int length;
  final int filled;
  final bool shake;
  final Color? dotColor;
  final Color? activeDotColor;

  @override
  State<PinDots> createState() => _PinDotsState();
}

class _PinDotsState extends State<PinDots> with TickerProviderStateMixin {
  late AnimationController _shakeController;
  late Animation<double> _offset;
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _offset = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 12.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: 12.0, end: -12.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -12.0, end: 8.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 8.0, end: 0.0), weight: 1),
    ]).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.easeInOut),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
  }

  @override
  void didUpdateWidget(PinDots oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shake && !oldWidget.shake) {
      _shakeController.forward(from: 0);
    }
    if (widget.filled > oldWidget.filled) {
      _pulseController.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final borderColor = widget.dotColor ?? scheme.primary;
    final fillColor = widget.activeDotColor ?? scheme.primary;

    return AnimatedBuilder(
      animation: _offset,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(_offset.value, 0),
          child: child,
        );
      },
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(widget.length, (i) {
          final filled = i < widget.filled;
          final isLatest = i == widget.filled - 1 && filled;
          return AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              final scale = isLatest ? 1.0 + _pulseController.value * 0.2 : 1.0;
              return Transform.scale(
                scale: scale,
                child: child,
              );
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? fillColor : Colors.transparent,
                border: Border.all(color: borderColor, width: 2),
              ),
            ),
          );
        }),
      ),
    );
  }
}
