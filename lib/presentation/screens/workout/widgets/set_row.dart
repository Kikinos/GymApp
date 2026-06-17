import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/weight_formatter.dart';
import '../../../../domain/entities/active_workout.dart';

/// Single set row in active workout table.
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
    return Column(
      children: [
        if (isNewPr && set.isCompleted)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 4),
            color: AppColors.secondary.withValues(alpha: 0.2),
            child: Text(
              AppStrings.newPr,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppColors.secondary,
                    fontWeight: FontWeight.bold,
                  ),
            ),
          ).animate().fadeIn().slideY(begin: -0.5),
        Container(
          color: set.isCompleted
              ? AppColors.success.withValues(alpha: 0.15)
              : null,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Row(
            children: [
              Expanded(child: Text('${set.setNumber}')),
              Expanded(
                child: Text(set.previousBest ?? '—', style: Theme.of(context).textTheme.bodySmall),
              ),
              Expanded(
                child: SizedBox(
                  width: 56,
                  child: TextField(
                    enabled: !set.isCompleted,
                    decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.all(8)),
                    keyboardType: TextInputType.number,
                    controller: TextEditingController(
                      text: set.weight != null
                          ? (useLbs ? kgToLbs(set.weight!).toStringAsFixed(1) : set.weight.toString())
                          : '',
                    ),
                    onChanged: (v) {
                      final parsed = parseWeightToKg(v, useLbs: useLbs);
                      onWeightChanged(parsed);
                    },
                  ),
                ),
              ),
              Expanded(
                child: SizedBox(
                  width: 48,
                  child: TextField(
                    enabled: !set.isCompleted,
                    decoration: const InputDecoration(isDense: true, contentPadding: EdgeInsets.all(8)),
                    keyboardType: TextInputType.number,
                    controller: TextEditingController(text: '${set.reps}'),
                    onChanged: (v) {
                      final n = int.tryParse(v);
                      if (n != null) onRepsChanged(n);
                    },
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  set.isCompleted ? Icons.check_circle : Icons.circle_outlined,
                  color: set.isCompleted ? AppColors.success : null,
                ),
                onPressed: onComplete,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
