import 'package:flutter/material.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/entities/app_settings.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Volba týdenního cíle tlačítky − a + v rozsahu
/// [AppSettings.minWeeklyGoal]–[AppSettings.maxWeeklyGoal].
class WeeklyGoalStepper extends StatelessWidget {
  const WeeklyGoalStepper({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final canDecrease = value > AppSettings.minWeeklyGoal;
    final canIncrease = value < AppSettings.maxWeeklyGoal;

    return Container(
      decoration: BoxDecoration(
        color:
            isDark ? AppColors.surfaceVariant : AppColors.lightSurfaceVariant,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: AppStrings.decreaseGoal,
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.minus, size: 16),
            onPressed: canDecrease ? () => onChanged(value - 1) : null,
          ),
          SizedBox(
            width: 28,
            child: Semantics(
              label: '${AppStrings.weeklyGoal}: $value',
              excludeSemantics: true,
              child: Text(
                '$value',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: AppColors.readableAccent(isDark),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: AppStrings.increaseGoal,
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.plus, size: 16),
            onPressed: canIncrease ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}
