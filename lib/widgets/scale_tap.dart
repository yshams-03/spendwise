import 'package:flutter/material.dart';

import '../utils/haptics.dart';

/// Tap target with press-down scale and optional haptic.
class ScaleTap extends StatefulWidget {
  const ScaleTap({
    super.key,
    required this.child,
    required this.onTap,
    this.enabled = true,
    this.haptic = true,
    this.scale = 0.95,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;
  final bool haptic;
  final double scale;

  @override
  State<ScaleTap> createState() => _ScaleTapState();
}

class _ScaleTapState extends State<ScaleTap> {
  bool _pressed = false;

  void _handleTap() {
    if (!widget.enabled || widget.onTap == null) return;
    if (widget.haptic) AppHaptics.lightTap();
    widget.onTap!();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: widget.enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: widget.enabled
          ? (_) {
              setState(() => _pressed = false);
              _handleTap();
            }
          : null,
      onTapCancel: widget.enabled ? () => setState(() => _pressed = false) : null,
      child: AnimatedScale(
        scale: _pressed ? widget.scale : 1.0,
        duration: const Duration(milliseconds: 60),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
