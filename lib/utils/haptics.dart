import 'package:flutter/services.dart';

/// Centralized haptic feedback for consistent micro-interactions.
class AppHaptics {
  static void lightTap() => HapticFeedback.lightImpact();
  static void mediumTap() => HapticFeedback.mediumImpact();
  static void heavyTap() => HapticFeedback.heavyImpact();
  static void selection() => HapticFeedback.selectionClick();
  static void refreshPop() => HapticFeedback.mediumImpact();

  static void pinDigit() => lightTap();
  static void pinComplete() => mediumTap();
  static void toggle() => selection();
  static void overspend() => heavyTap();
}
