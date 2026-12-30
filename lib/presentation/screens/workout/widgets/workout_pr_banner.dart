import 'package:flutter/material.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/utils/weight_formatter.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:lucide_icons/lucide_icons.dart';

class WorkoutPrBanner extends StatelessWidget {
  const WorkoutPrBanner({
    required this.exercises,
    required this.prIds,
    required this.useLbs,
    super.key,
  });

  final List<ActiveExercise> exercises;
  final Set<String> prIds;
  final bool useLbs;

  @override
  Widget build(BuildContext context) {
    if (prIds.isEmpty) return const SizedBox.shrink();

    // Poslední série s rekordem v pořadí tréninku.
    String? text;
    for (final e in exercises) {
      for (final s in e.sets) {
        if (prIds.contains(s.id)) {
          final value = s.weight != null
              ? formatWeight(s.weight, useLbs: useLbs)
              : '${s.reps} opak.';
          text = '${AppStrings.newRecord} — ${e.exerciseName} $value';
        }
      }
    }
    if (text == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final ink = isDark ? AppColors.primary : AppColors.accentInkStrong;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: isDark ? 0.1 : 0.3),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark
                ? AppColors.primary.withValues(alpha: 0.35)
                : const Color(0xFFA9C94A),
          ),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.trophy, size: 16, color: ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
