import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../domain/entities/active_workout.dart';
import '../../../widgets/exercise_thumbnail.dart';
import 'set_row.dart';

/// Expandable exercise card in an active workout.
class ExerciseCard extends StatelessWidget {
  const ExerciseCard({
    required this.exercise,
    required this.exerciseIndex,
    required this.useLbs,
    required this.newPrSetIds,
    required this.onToggleExpanded,
    required this.onCompleteSet,
    required this.onUpdateSet,
    required this.onAddSet,
    super.key,
  });

  final ActiveExercise exercise;
  final int exerciseIndex;
  final bool useLbs;
  final Set<String> newPrSetIds;
  final VoidCallback onToggleExpanded;
  final void Function(int setIndex) onCompleteSet;
  final void Function(int setIndex, int? reps, double? weight) onUpdateSet;
  final VoidCallback onAddSet;

  @override
  Widget build(BuildContext context) {
    final done = exercise.sets.where((set) => set.isCompleted).length;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.onSurface : AppColors.lightOnSurface;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Column(
        children: [
          ListTile(
            onTap: onToggleExpanded,
            contentPadding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
            title: Text(exercise.exerciseName),
            subtitle: Text(
              '$done / ${exercise.sets.length} ${AppStrings.set.toLowerCase()}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: done > 0 ? AppColors.primary : muted,
                  ),
            ),
            leading: exercise.exerciseGifUrl != null
                ? ExerciseThumbnail(
                    gifUrl: exercise.exerciseGifUrl!,
                    width: 48,
                    height: 48,
                    borderRadius: BorderRadius.circular(12),
                    iconSize: 24,
                    animated: false,
                  )
                : const Icon(Icons.fitness_center),
            trailing: Icon(
              exercise.isExpanded
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded,
            ),
          ),
          if (exercise.isExpanded) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
              child: Row(
                children: [
                  const SizedBox(width: SetTableMetrics.setWidth),
                  Expanded(
                    child: Text(
                      AppStrings.previous,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                  SizedBox(
                    width: SetTableMetrics.weightWidth,
                    child: Text(
                      useLbs ? 'lbs' : 'kg',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                  const SizedBox(width: SetTableMetrics.gap),
                  SizedBox(
                    width: SetTableMetrics.repsWidth,
                    child: Text(
                      AppStrings.reps,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                  const SizedBox(width: SetTableMetrics.checkWidth),
                ],
              ),
            ),
            ...exercise.sets.asMap().entries.map((entry) {
              final setIndex = entry.key;
              final set = entry.value;
              return SetRow(
                set: set,
                useLbs: useLbs,
                isNewPr: newPrSetIds.contains(set.id),
                onComplete: () => onCompleteSet(setIndex),
                onRepsChanged: (reps) => onUpdateSet(setIndex, reps, null),
                onWeightChanged: (weight) => onUpdateSet(setIndex, null, weight),
              );
            }),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
                child: TextButton.icon(
                  onPressed: onAddSet,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text(AppStrings.addSet),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
