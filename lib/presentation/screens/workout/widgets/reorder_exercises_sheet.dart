import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/presentation/providers/active_workout_provider.dart';
import 'package:gym_log/presentation/widgets/exercise_thumbnail.dart';

/// Změna pořadí cviků přetažením. Změny se projeví hned.
class ReorderExercisesSheet extends ConsumerWidget {
  const ReorderExercisesSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final exercises =
        ref.watch(activeWorkoutProvider.select((s) => s?.exercises)) ??
            const <ActiveExercise>[];
    final notifier = ref.read(activeWorkoutProvider.notifier);

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 4),
              child: Text(
                AppStrings.reorderExercises,
                style: theme.textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                AppStrings.reorderHint,
                style: theme.textTheme.bodySmall,
              ),
            ),
            Flexible(
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                itemCount: exercises.length,
                // ReorderableListView hlásí cílový index před vyjmutím.
                onReorder: (from, to) =>
                    notifier.moveExercise(from, to > from ? to - 1 : to),
                itemBuilder: (context, i) {
                  final exercise = exercises[i];
                  return ListTile(
                    key: ValueKey(exercise.id),
                    leading: ExerciseThumbnail(
                      gifUrl: exercise.exerciseGifUrl ?? '',
                      width: 40,
                      height: 40,
                      animated: false,
                      borderRadius: BorderRadius.circular(10),
                      iconSize: 18,
                    ),
                    title: Text(
                      exercise.exerciseName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: ReorderableDragStartListener(
                      index: i,
                      child: const Padding(
                        padding: EdgeInsets.all(8),
                        child: Icon(Icons.drag_handle),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(AppStrings.done),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Spodní část: pauza (když běží) a hlavní tlačítko.
