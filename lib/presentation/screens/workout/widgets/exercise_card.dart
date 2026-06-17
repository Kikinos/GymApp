import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../domain/entities/active_workout.dart';
import '../../../widgets/exercise_thumbnail.dart';
import 'set_row.dart';
/// Expandable exercise card in active workout.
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
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          ListTile(
            onTap: onToggleExpanded,
            title: Text(exercise.exerciseName),
            leading: exercise.exerciseGifUrl != null
                ? ExerciseThumbnail(
                    gifUrl: exercise.exerciseGifUrl!,
                    width: 48,
                    height: 48,
                    borderRadius: BorderRadius.circular(8),
                    iconSize: 24,
                    animated: false,
                  )
                : const Icon(Icons.fitness_center),
            trailing: Icon(
              exercise.isExpanded ? Icons.expand_less : Icons.expand_more,
            ),
          ),
          if (exercise.isExpanded) ...[
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(child: Text(AppStrings.set, style: Theme.of(context).textTheme.labelSmall)),
                  Expanded(child: Text(AppStrings.previous, style: Theme.of(context).textTheme.labelSmall)),
                  Expanded(child: Text(useLbs ? 'lbs' : 'kg', style: Theme.of(context).textTheme.labelSmall)),
                  Expanded(child: Text(AppStrings.reps, style: Theme.of(context).textTheme.labelSmall)),
                  const SizedBox(width: 40),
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
            TextButton.icon(
              onPressed: onAddSet,
              icon: const Icon(Icons.add),
              label: const Text(AppStrings.addSet),
            ),
          ],
        ],
      ),
    );
  }
}
