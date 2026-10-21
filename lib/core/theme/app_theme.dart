import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_colors.dart';

/// Material 3 motiv GymLogu s typografií Space Grotesk.
///
/// Motivy se staví jednou a drží se v paměti — `AppTheme.dark()` se volá při
/// každém překreslení kořenového widgetu a skládání textového motivu
/// s Google Fonts není zadarmo.
abstract final class AppTheme {
  static final ThemeData _dark = _buildTheme(Brightness.dark);
  static final ThemeData _light = _buildTheme(Brightness.light);

  static ThemeData dark() => _dark;
  static ThemeData light() => _light;

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final onText =
        isDark ? AppColors.onBackground : AppColors.lightOnBackground;
    final onTextSecondary =
        isDark ? AppColors.onSurface : AppColors.lightOnSurface;
    final background =
        isDark ? AppColors.background : AppColors.lightBackground;
    final surface = isDark ? AppColors.surface : AppColors.lightSurface;
    final surfaceVariant =
        isDark ? AppColors.surfaceVariant : AppColors.lightSurfaceVariant;
    final outline = isDark ? AppColors.outline : AppColors.lightOutline;

    // Akcent na text a ikony: limetka svítí jen na tmavém pozadí.
    final accentInk = AppColors.readableAccent(isDark);
    final danger = AppColors.dangerFor(isDark);

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      secondary: AppColors.accent,
      onSecondary: AppColors.onPrimary,
      error: danger,
      onError: isDark ? AppColors.onPrimary : Colors.white,
      surface: surface,
      onSurface: onTextSecondary,
      onBackground: onText,
    );

    final base = GoogleFonts.spaceGroteskTextTheme(
      ThemeData(brightness: brightness).textTheme,
    );

    final textTheme = base.copyWith(
      displayLarge: base.displayLarge?.copyWith(
        fontSize: 38,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
        height: 1.06,
        color: onText,
      ),
      displayMedium: base.displayMedium?.copyWith(color: onText),
      displaySmall: base.displaySmall?.copyWith(color: onText),
      headlineLarge: base.headlineLarge?.copyWith(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: onText,
      ),
      headlineMedium: base.headlineMedium?.copyWith(color: onText),
      headlineSmall: base.headlineSmall?.copyWith(color: onText),
      titleLarge: base.titleLarge?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
        color: onText,
      ),
      titleMedium: base.titleMedium?.copyWith(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: onText,
      ),
      titleSmall: base.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: onText,
      ),
      bodyLarge: base.bodyLarge?.copyWith(
        fontSize: 16,
        color: onTextSecondary,
      ),
      bodyMedium: base.bodyMedium?.copyWith(
        fontSize: 14,
        color: onTextSecondary,
      ),
      bodySmall: base.bodySmall?.copyWith(
        color: onTextSecondary.withValues(alpha: 0.85),
      ),
      // Popisky sekcí v designu jsou prostrkané verzálky.
      labelLarge: base.labelLarge?.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: onText,
      ),
      labelMedium: base.labelMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 1.6,
        color: onTextSecondary,
      ),
      labelSmall: base.labelSmall?.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 2.2,
        color: onTextSecondary,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      iconTheme: IconThemeData(color: onTextSecondary),
      listTileTheme: ListTileThemeData(
        iconColor: accentInk,
        textColor: onText,
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: outline),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? AppColors.surface : AppColors.lightSurface,
        labelStyle: TextStyle(color: onTextSecondary),
        hintStyle: TextStyle(
          color: onTextSecondary.withValues(alpha: 0.6),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accentInk, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: danger, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: 1.4,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: accentInk),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: accentInk,
          side: BorderSide(color: accentInk.withValues(alpha: 0.5)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: onText,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge,
        iconTheme: IconThemeData(color: onText),
      ),
      dividerTheme: DividerThemeData(color: outline),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceVariant,
        side: BorderSide.none,
        labelStyle: textTheme.bodySmall,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? AppColors.surfaceVariant : onText,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: isDark ? onText : AppColors.lightBackground,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        elevation: isDark ? 0 : 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.onPrimary;
          }
          return isDark ? AppColors.dim : AppColors.lightSurface;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary;
          }
          return isDark ? AppColors.outline : AppColors.lightOutline;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accentInk,
        linearTrackColor: outline,
        circularTrackColor: outline,
      ),
    );
  }
}
