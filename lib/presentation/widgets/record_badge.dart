import 'package:flutter/material.dart';
import 'package:gym_log/core/constants/app_colors.dart';

/// Odznak „PR“ / „2× PR“ u tréninku, ve kterém padly osobní rekordy.
class RecordBadge extends StatelessWidget {
  const RecordBadge({required this.count, super.key});

  /// Počet rekordů; u jednoho se číslo nepíše.
  final int count;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label = count > 1 ? '$count× PR' : 'PR';

    return Semantics(
      label: count > 1
          ? 'Osobní rekordy v tomto tréninku: $count'
          : 'Osobní rekord v tomto tréninku',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.4),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
            color: isDark ? AppColors.primary : AppColors.accentInkStrong,
          ),
        ),
      ),
    );
  }
}
