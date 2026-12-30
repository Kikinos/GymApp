import 'package:flutter/material.dart';

/// PRogress color palette — limetkový akcent na tmavě zelenočerné / světlé.
///
/// Limetka slouží jako **výplň** (tlačítka, přepínače, aktivní prvky), kde na
/// ní leží tmavý text. Pro **text a ikony ve světlém režimu** se používá
/// [accentInk], protože limetka na bílé má kontrast 1,3 : 1 a je nečitelná.
abstract final class AppColors {
  // ---------- Tmavý režim ----------
  static const background = Color(0xFF0A0C0A);
  static const surface = Color(0xFF151915);
  static const surfaceVariant = Color(0xFF1E241E);
  static const outline = Color(0xFF2A332A);
  static const onBackground = Color(0xFFF2F5F2);
  static const onSurface = Color(0xFF9AA39A);
  static const dim = Color(0xFF5F6B5F);

  // ---------- Akcent (společný oběma režimům) ----------
  static const primary = Color(0xFFC8F53A);
  static const primaryVariant = Color(0xFFD9FF5E);
  static const accent = Color(0xFFC8F53A);
  static const accentSoft = Color(0xFFE2FF8A);
  static const onPrimary = Color(0xFF0A0C0A);

  /// Ztmavená limetka pro text a ikony na světlém pozadí (kontrast 4,9 : 1).
  static const accentInk = Color(0xFF5F7A12);
  static const accentInkStrong = Color(0xFF43560D);

  static const success = Color(0xFFC8F53A);

  /// Destruktivní akce. Ve světlém režimu se používá [lightDanger].
  static const secondary = Color(0xFFE5484D);
  static const danger = Color(0xFFE5484D);
  static const lightDanger = Color(0xFFC0282F);

  // ---------- Světlý režim ----------
  static const lightBackground = Color(0xFFFAFBF8);
  static const lightSurface = Color(0xFFFFFFFF);
  static const lightSurfaceVariant = Color(0xFFF1F4EC);
  static const lightOutline = Color(0xFFE2E7DA);
  static const lightOnBackground = Color(0xFF101410);
  static const lightOnSurface = Color(0xFF5C655C);
  static const lightDim = Color(0xFF8A938A);
  static const lightInk = Color(0xFF5F7A12);

  /// Akcent použitelný na text a ikony: limetka na tmavém, ztmavená na světlém.
  static Color readableAccent(bool isDark) => isDark ? primary : accentInk;

  /// Barva destruktivní akce podle režimu.
  static Color dangerFor(bool isDark) => isDark ? danger : lightDanger;
}
