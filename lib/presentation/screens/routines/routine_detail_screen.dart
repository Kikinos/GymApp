import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../domain/entities/routine.dart';
import '../../providers/active_workout_provider.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/routine_provider.dart';
import '../../widgets/section_header.dart';
import 'widgets/routine_exercise_plan_card.dart';

/// Routine detail — view plan and start workout.
class RoutineDetailScreen extends ConsumerWidget {
  const RoutineDetailScreen({required this.routineId, super.key});

  final String routineId;

  Future<void> _startWorkout(BuildContext context, WidgetRef ref, Routine routine) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final startWorkout = await ref.read(startWorkoutProvider.future);
    final state = await startWorkout(userId: user.id, routine: routine);

    ref.read(activeWorkoutProvider.notifier).init(state);
    if (context.mounted) {
      context.push('/workout/${state.sessionId}');
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.deleteRoutine),
        content: const Text(AppStrings.deleteRoutineConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final repo = await ref.read(routineRepositoryProvider.future);
    await repo.deleteRoutine(routineId);
    ref.invalidate(routinesProvider);
    if (context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routineAsync = ref.watch(routineByIdProvider(routineId));

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: routineAsync.when(
          data: (r) => Text(r?.name ?? AppStrings.routines),
          loading: () => const Text(AppStrings.routines),
          error: (_, __) => const Text(AppStrings.routines),
        ),
      ),
      body: routineAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (routine) {
          if (routine == null) {
            return const Center(child: Text('Rutina nenalezena.'));
          }

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              FilledButton.icon(
                onPressed: () => _startWorkout(context, ref, routine),
                icon: const Icon(LucideIcons.play, size: 22),
                label: const Text(
                  'Spustit rutinu',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          context.push('/routines/$routineId/edit'),
                      icon: const Icon(LucideIcons.pencil, size: 18),
                      label: const Text(AppStrings.editRoutine),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _confirmDelete(context, ref),
                      icon: Icon(
                        LucideIcons.trash2,
                        size: 18,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      label: Text(
                        AppStrings.deleteRoutine,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: BorderSide(
                          color: Theme.of(context)
                              .colorScheme
                              .error
                              .withValues(alpha: 0.6),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              const SectionHeader(title: 'Obsah tréninku'),
              if (routine.exercises.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: AppDecorations.glowCard(
                    Theme.of(context).brightness == Brightness.dark,
                  ),
                  child: const Text('Rutina zatím nemá žádné cviky.'),
                )
              else
                ...routine.exercises.map(
                  (ex) => RoutineExercisePlanCard(exercise: ex),
                ),
            ],
          );
        },
      ),
    );
  }
}
