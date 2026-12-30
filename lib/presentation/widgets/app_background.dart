import 'package:flutter/material.dart';

import 'package:gym_log/core/constants/app_colors.dart';

/// Čisté pozadí obrazovky podle designu — bez gradientů a dekorací.
class AppBackground extends StatelessWidget {
  const AppBackground({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ColoredBox(
      color: isDark ? AppColors.background : AppColors.lightBackground,
    );
  }
}
