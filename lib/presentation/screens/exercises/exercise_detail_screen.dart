import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_strings.dart';
import '../../widgets/error_view.dart';
import '../../../domain/entities/routine.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/routine_provider.dart';
import '../../widgets/exercise_thumbnail.dart';

/// Exercise detail screen.
class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({required this.exerciseId, super.key});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = ref.watch(exerciseDetailProvider(exerciseId));
    final routines = ref.watch(routinesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.exerciseDetail)),
      body: exercise.when(
        data: (ex) {
          if (ex == null) {
            return const Center(child: Text('Cvik nenalezen.'));
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Hero(
                  tag: 'exercise_${ex.id}',
                  child: ExerciseThumbnail(
                    gifUrl: ex.gifUrl,
                    height: 240,
                    borderRadius: BorderRadius.circular(16),
                    iconSize: 48,
                  ),
                ),
                const SizedBox(height: 16),
                Text(ex.name, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                if (ex.bodyParts.isNotEmpty)
                  Text('Svalová skupina: ${ex.bodyParts.join(', ')}'),
                if (ex.targetMuscles.isNotEmpty)
                  Text(
                      '${AppStrings.targetMuscles}: ${ex.targetMuscles.join(', ')}'),
                if (ex.equipments.isNotEmpty)
                  Text('${AppStrings.equipment}: ${ex.equipments.join(', ')}'),
                const SizedBox(height: 16),
                Text(AppStrings.instructions,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                ...ex.instructions.map((step) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(step),
                    )),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () =>
                      _showAddToRoutine(context, ref, ex.id, routines),
                  child: const Text(AppStrings.addToRoutine),
                ),
              ],
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => ErrorView(
          error: e,
          stackTrace: st,
          onRetry: () => ref.invalidate(exerciseDetailProvider(exerciseId)),
        ),
      ),
    );
  }

  Future<void> _showAddToRoutine(
    BuildContext context,
    WidgetRef ref,
    String exerciseId,
    AsyncValue<List<Routine>> routines,
  ) async {
    final exercise = await ref.read(exerciseDetailProvider(exerciseId).future);
    if (exercise == null || !context.mounted) return;

    routines.whenData((list) async {
      if (list.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nejdříve vytvořte rutinu.')),
        );
        return;
      }

      final selected = await showModalBottomSheet<Routine>(
        context: context,
        builder: (ctx) => Column(
          mainAxisSize: MainAxisSize.min,
          children: list
              .map((r) => ListTile(
                    title: Text(r.name),
                    onTap: () => Navigator.pop(ctx, r),
                  ))
              .toList(),
        ),
      );

      if (selected == null) return;

      // ID musí být UUID — sloupec routine_exercises.id ho vyžaduje.
      const uuid = Uuid();
      final updatedExercises = [
        ...selected.exercises,
        RoutineExercise(
          id: uuid.v4(),
          exerciseId: exercise.id,
          exerciseName: exercise.name,
          exerciseGifUrl: exercise.gifUrl,
          orderIndex: selected.exercises.length,
          sets: [RoutineSetPlan(id: uuid.v4())],
        ),
      ];

      final repo = await ref.read(routineRepositoryProvider.future);
      await repo.updateRoutine(selected.copyWith(
        exercises: updatedExercises,
        updatedAt: DateTime.now(),
      ));
      ref.invalidate(routinesProvider);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Přidáno do rutiny ${selected.name}')),
        );
      }
    });
  }
}
