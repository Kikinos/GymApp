import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Shared gradients and box decorations for GymLog UI.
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
    colors: [
      AppColors.primary,
      AppColors.primaryVariant,
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient backgroundGradient(bool isDark) => LinearGradient(
        colors: isDark
            ? [
                AppColors.background,
                const Color(0xFF101610),
                AppColors.background,
              ]
            : [
                AppColors.lightBackground,
                const Color(0xFFF8FAF3),
                AppColors.lightBackground,
              ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );

  static BoxDecoration navBar(bool isDark) => BoxDecoration(
        color: isDark
            ? AppColors.surface.withValues(alpha: 0.96)
            : AppColors.lightSurface.withValues(alpha: 0.96),
        border: Border(
          top: BorderSide(
            color: (isDark ? AppColors.outline : AppColors.lightOutline)
                .withValues(alpha: 0.6),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isDark ? 0.08 : 0.12),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      );

  static BoxDecoration glowCard(bool isDark) => BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: isDark ? AppColors.surface : AppColors.lightSurface,
        border: Border.all(
          color: isDark
              ? AppColors.outline.withValues(alpha: 0.85)
              : AppColors.lightOutline,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isDark ? 0.04 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      );

  static BoxDecoration limeCircle() => BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary,
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      );
}
