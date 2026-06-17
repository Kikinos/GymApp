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
    colors: [AppColors.primary, AppColors.accent],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const heroGradient = LinearGradient(
    colors: [
      Color(0xFF3D35B0),
      AppColors.primary,
      AppColors.accent,
    ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient backgroundGradient(bool isDark) => LinearGradient(
        colors: isDark
            ? [
                AppColors.background,
                const Color(0xFF14102A),
                AppColors.background,
              ]
            : [
                AppColors.lightBackground,
                const Color(0xFFF0EEFF),
                AppColors.lightBackground,
              ],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );

  static BoxDecoration navBar(bool isDark) => BoxDecoration(
        color: isDark
            ? AppColors.surface.withValues(alpha: 0.92)
            : AppColors.lightSurface.withValues(alpha: 0.95),
        border: Border(
          top: BorderSide(
            color: (isDark ? AppColors.outline : AppColors.lightOutline)
                .withValues(alpha: 0.5),
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.08),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      );

  static BoxDecoration glowCard(bool isDark) => BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: isDark
              ? [
                  AppColors.surface,
                  AppColors.surfaceVariant.withValues(alpha: 0.8),
                ]
              : [
                  AppColors.lightSurface,
                  const Color(0xFFF8F7FF),
                ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: isDark ? 0.25 : 0.15),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: isDark ? 0.08 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      );
}
