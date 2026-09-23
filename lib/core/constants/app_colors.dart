import 'package:flutter/material.dart';

/// GymLog color palette — lime accent on dark olive / cream light.
abstract final class AppColors {
  // Dark theme (default)
  static const background = Color(0xFF0A0F0A);
  static const surface = Color(0xFF121812);
  static const surfaceVariant = Color(0xFF1A221A);
  static const primary = Color(0xFFC8F53A);
  static const primaryVariant = Color(0xFFD6FF5C);
  static const accent = Color(0xFFC8F53A);
  static const accentSoft = Color(0xFFE2FF8A);
  static const onPrimary = Color(0xFF0A0F0A);
  static const secondary = Color(0xFFFF5C6A);
  static const success = Color(0xFFC8F53A);
  static const onBackground = Color(0xFFF2F5EC);
  static const onSurface = Color(0xFFA8B09C);
  static const outline = Color(0xFF243024);

  // Light theme
  static const lightBackground = Color(0xFFF3F5EE);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceVariant = Color(0xFFE8ECE0);
  static const lightOnBackground = Color(0xFF121812);
  static const lightOnSurface = Color(0xFF3E4638);
  static const lightOutline = Color(0xFFC9D0BB);
  static const lightInk = Color(0xFF1A2414);

  /// Lime on dark, dark olive on light — readable on cards.
  static Color readableAccent(bool isDark) => isDark ? primary : lightInk;
}
