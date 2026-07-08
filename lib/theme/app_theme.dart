import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  // Primary
  static const teal = Color(0xFF1A5F7A);
  static const tealLight = Color(0xFF2A8FAF);
  static const tealDark = Color(0xFF0F3D4F);

  // Accent
  static const amber = Color(0xFFFFB703);
  static const amberLight = Color(0xFFFFD166);

  // Semantic
  static const success = Color(0xFF2D9C5E);
  static const error = Color(0xFFE63946);
  static const warning = Color(0xFFF4A261);

  // Neutrals (Light)
  static const background = Color(0xFFF8F9FA);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceVariant = Color(0xFFF1F3F5);
  static const onSurface = Color(0xFF212529);
  static const onSurfaceVariant = Color(0xFF6C757D);
  static const divider = Color(0xFFDEE2E6);

  // Neutrals (Dark)
  static const darkBackground = Color(0xFF121212);
  static const darkSurface = Color(0xFF1E1E1E);
  static const darkSurfaceVariant = Color(0xFF2A2A2A);
  static const darkOnSurface = Color(0xFFE9ECEF);
  static const darkOnSurfaceVariant = Color(0xFFADB5BD);
  static const darkDivider = Color(0xFF343A40);

  // Legacy aliases
  static const primary = teal;
  static const accent = amber;
}

class AppSpacing {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;
}

class AppShapes {
  static const cardRadius = 20.0;
  static const sheetRadius = 28.0;
  static const buttonRadius = 12.0;
  static const chipRadius = 8.0;
  static const fabRadius = 50.0;
}

class AppTheme {
  static ThemeData get lightTheme => _build(Brightness.light);
  static ThemeData get darkTheme => _build(Brightness.dark);

  static ThemeData light() => lightTheme;
  static ThemeData dark() => darkTheme;

  static TextTheme _textTheme(Brightness brightness) {
    final base = brightness == Brightness.dark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;
    return GoogleFonts.interTextTheme(base).copyWith(
      displayLarge: GoogleFonts.inter(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: brightness == Brightness.dark
            ? AppColors.darkOnSurface
            : AppColors.onSurface,
      ),
      displayMedium: GoogleFonts.inter(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: brightness == Brightness.dark
            ? AppColors.darkOnSurface
            : AppColors.onSurface,
      ),
      headlineLarge: GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        color: brightness == Brightness.dark
            ? AppColors.darkOnSurface
            : AppColors.onSurface,
      ),
      headlineMedium: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: brightness == Brightness.dark
            ? AppColors.darkOnSurface
            : AppColors.onSurface,
      ),
      titleLarge: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: brightness == Brightness.dark
            ? AppColors.darkOnSurface
            : AppColors.onSurface,
      ),
      bodyLarge: GoogleFonts.inter(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: brightness == Brightness.dark
            ? AppColors.darkOnSurface
            : AppColors.onSurface,
      ),
      bodyMedium: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: brightness == Brightness.dark
            ? AppColors.darkOnSurfaceVariant
            : AppColors.onSurfaceVariant,
      ),
      labelLarge: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: brightness == Brightness.dark
            ? AppColors.darkOnSurface
            : AppColors.onSurface,
      ),
      labelMedium: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: brightness == Brightness.dark
            ? AppColors.darkOnSurfaceVariant
            : AppColors.onSurfaceVariant,
      ),
    );
  }

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final textTheme = _textTheme(brightness);

    final scheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.teal,
      onPrimary: Colors.white,
      primaryContainer: AppColors.teal.withValues(alpha: isDark ? 0.25 : 0.12),
      onPrimaryContainer: isDark ? AppColors.darkOnSurface : AppColors.tealDark,
      secondary: AppColors.amber,
      onSecondary: AppColors.onSurface,
      secondaryContainer: AppColors.amber.withValues(alpha: 0.2),
      onSecondaryContainer: AppColors.onSurface,
      error: AppColors.error,
      onError: Colors.white,
      surface: isDark ? AppColors.darkSurface : AppColors.surface,
      onSurface: isDark ? AppColors.darkOnSurface : AppColors.onSurface,
      onSurfaceVariant:
          isDark ? AppColors.darkOnSurfaceVariant : AppColors.onSurfaceVariant,
      outline: isDark ? AppColors.darkDivider : AppColors.divider,
      surfaceContainerHighest:
          isDark ? AppColors.darkSurfaceVariant : AppColors.surfaceVariant,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor:
          isDark ? AppColors.darkBackground : AppColors.background,
      textTheme: textTheme,
      dividerTheme: DividerThemeData(
        color: isDark ? AppColors.darkDivider : AppColors.divider,
        thickness: 1,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        foregroundColor: scheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.headlineLarge,
      ),
      cardTheme: CardThemeData(
        elevation: isDark ? 0 : 1,
        shadowColor: isDark ? Colors.transparent : AppColors.teal.withValues(alpha: 0.05),
        surfaceTintColor: AppColors.teal.withValues(alpha: 0.05),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShapes.cardRadius),
          side: isDark
              ? const BorderSide(color: AppColors.darkDivider, width: 1)
              : BorderSide.none,
        ),
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        indicatorColor: AppColors.teal.withValues(alpha: 0.15),
        labelTextStyle: WidgetStatePropertyAll(textTheme.labelMedium),
        height: 64,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShapes.chipRadius),
        ),
        side: BorderSide(color: scheme.outline),
        selectedColor: AppColors.teal,
        secondarySelectedColor: AppColors.teal,
        labelStyle: textTheme.labelLarge,
        secondaryLabelStyle: textTheme.labelLarge?.copyWith(color: Colors.white),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppShapes.buttonRadius),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppShapes.buttonRadius),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppShapes.buttonRadius),
          borderSide: const BorderSide(color: AppColors.teal, width: 2),
        ),
        filled: true,
        fillColor: isDark ? AppColors.darkSurfaceVariant : AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppShapes.sheetRadius),
          ),
        ),
        showDragHandle: false,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.white;
          return isDark ? AppColors.darkOnSurfaceVariant : Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return AppColors.teal;
          return isDark ? AppColors.darkDivider : AppColors.divider;
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.teal,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppShapes.buttonRadius),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.teal,
          side: const BorderSide(color: AppColors.teal),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppShapes.buttonRadius),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
