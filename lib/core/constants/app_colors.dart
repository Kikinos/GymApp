import 'package:flutter/material.dart';

/// GymLog color palette.
abstract final class AppColors {
  // Dark theme (default)
  static const background = Color(0xFF0B0B12);
  static const surface = Color(0xFF16161F);
  static const surfaceVariant = Color(0xFF22222E);
  static const primary = Color(0xFF7B6CFF);
  static const primaryVariant = Color(0xFF9D8FFF);
  static const accent = Color(0xFFFF5C8A);
  static const accentSoft = Color(0xFFFF8FB3);
  static const onPrimary = Color(0xFFFFFFFF);
  static const secondary = Color(0xFFFF6B6B);
  static const success = Color(0xFF3DDC97);
  static const onBackground = Color(0xFFF4F4F8);
  static const onSurface = Color(0xFFB8B8C8);
  static const outline = Color(0xFF2E2E3A);

  // Light theme
  static const lightBackground = Color(0xFFF4F3FA);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceVariant = Color(0xFFEDEAF8);
  static const lightOnBackground = Color(0xFF12121A);
  static const lightOnSurface = Color(0xFF5A5A6E);
  static const lightOutline = Color(0xFFD8D4EC);
}
