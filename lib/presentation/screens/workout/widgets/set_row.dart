import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/weight_formatter.dart';
import '../../../../domain/entities/active_workout.dart';

/// Column widths shared with the exercise card header.
abstract final class SetTableMetrics {
  static const setWidth = 40.0;
  static const gap = 10.0;
  static const weightWidth = 108.0;
  static const repsWidth = 84.0;
  static const checkWidth = 44.0;
}

/// Single set row in the active workout table.
class SetRow extends StatelessWidget {
  const SetRow({
    required this.set,
    required this.useLbs,
    required this.isNewPr,
    required this.onComplete,
    required this.onRepsChanged,
    required this.onWeightChanged,
    super.key,
  });

  final ActiveSet set;
  final bool useLbs;
  final bool isNewPr;
  final VoidCallback onComplete;
  final ValueChanged<int> onRepsChanged;
  final ValueChanged<double?> onWeightChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onText =
        isDark ? AppColors.onBackground : AppColors.lightOnBackground;

    return Column(
      children: [
        if (isNewPr && set.isCompleted)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(12, 2, 12, 0),
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              AppStrings.newPr,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: isDark ? AppColors.primary : AppColors.lightInk,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ).animate().fadeIn().slideY(begin: -0.5),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: set.isCompleted
                  ? AppColors.primary.withValues(alpha: isDark ? 0.12 : 0.22)
                  : null,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: SetTableMetrics.setWidth,
                    child: Center(
                      child: Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: set.isCompleted
                              ? AppColors.primary
                              : (isDark
                                  ? AppColors.surfaceVariant
                                  : AppColors.lightSurfaceVariant),
                        ),
                        child: Text(
                          '${set.setNumber}',
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    color: set.isCompleted
                                        ? AppColors.onPrimary
                                        : onText,
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      set.previousBest ?? '—',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  SizedBox(
                    width: SetTableMetrics.weightWidth,
                    child: _SetField(
                      enabled: !set.isCompleted,
                      text: set.weight != null
                          ? (useLbs
                              ? kgToLbs(set.weight!).toStringAsFixed(1)
                              : set.weight.toString())
                          : '',
                      onChanged: (value) =>
                          onWeightChanged(parseWeightToKg(value, useLbs: useLbs)),
                    ),
                  ),
                  const SizedBox(width: SetTableMetrics.gap),
                  SizedBox(
                    width: SetTableMetrics.repsWidth,
                    child: _SetField(
                      enabled: !set.isCompleted,
                      text: '${set.reps}',
                      onChanged: (value) {
                        final reps = int.tryParse(value);
                        if (reps != null) onRepsChanged(reps);
                      },
                    ),
                  ),
                  SizedBox(
                    width: SetTableMetrics.checkWidth,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      icon: Icon(
                        set.isCompleted
                            ? Icons.check_circle
                            : Icons.circle_outlined,
                        color: set.isCompleted
                            ? AppColors.primary
                            : (isDark
                                ? AppColors.onSurface
                                : AppColors.lightOnSurface),
                      ),
                      onPressed: onComplete,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SetField extends StatelessWidget {
  const _SetField({
    required this.enabled,
    required this.text,
    required this.onChanged,
  });

  final bool enabled;
  final String text;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      enabled: enabled,
      textAlign: TextAlign.center,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      controller: TextEditingController(text: text),
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      ),
      onChanged: onChanged,
    );
  }
}
