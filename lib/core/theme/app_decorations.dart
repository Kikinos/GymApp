import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Sdílené gradienty a dekorace GymLogu.
///
/// Limetková záře se kreslí jen v tmavém režimu — na světlém pozadí z ní
/// zbude špinavý žlutý závoj. Světlý režim místo ní dostává neutrální stín.
abstract final class AppDecorations {
  static const primaryGradient = LinearGradient(
    colors: [AppColors.primary, AppColors.primaryVariant],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const accentGradient = LinearGradient(
    colors: [AppColors.primary, AppColors.primaryVariant],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const heroGradient = LinearGradient(
    colors: [AppColors.primary, AppColors.primaryVariant],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const _lightShadow = Color(0x14101410);

  static LinearGradient backgroundGradient(bool isDark) => LinearGradient(
        colors: isDark
            ? [
                AppColors.background,
                const Color(0xFF0D110D),
                AppColors.background,
              ]
            : [
                AppColors.lightBackground,
                const Color(0xFFF4F7EE),
                AppColors.lightBackground,
              ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );

  static BoxDecoration navBar(bool isDark) => BoxDecoration(
        color: isDark
            ? AppColors.background.withValues(alpha: 0.98)
            : AppColors.lightSurface,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.outline : AppColors.lightOutline,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? AppColors.primary.withValues(alpha: 0.06)
                : _lightShadow,
            blurRadius: isDark ? 24 : 16,
            offset: const Offset(0, -6),
          ),
        ],
      );

  static BoxDecoration glowCard(bool isDark) => BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: isDark ? AppColors.surface : AppColors.lightSurface,
        border: Border.all(
          color: isDark ? AppColors.outline : AppColors.lightOutline,
        ),
        boxShadow: [
          if (!isDark)
            const BoxShadow(
              color: _lightShadow,
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
        ],
      );

  /// Akcentní kolečko (tlačítko startu tréninku). V tmavém režimu svítí.
  static BoxDecoration limeCircle({bool isDark = true}) => BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary,
        boxShadow: [
          BoxShadow(
            color: isDark
                ? AppColors.primary.withValues(alpha: 0.45)
                : const Color(0x24101410),
            blurRadius: isDark ? 26 : 12,
            offset: Offset(0, isDark ? 0 : 4),
          ),
        ],
      );
}
