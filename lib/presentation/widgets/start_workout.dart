import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_strings.dart';
import '../../domain/entities/routine.dart';
import '../providers/active_workout_provider.dart';
import '../providers/dependency_providers.dart';
import 'error_view.dart';

/// Spustí trénink z rutiny a otevře jeho obrazovku.
///
/// Když už jiný trénink běží, nejdřív se zeptá — dřív se běžící trénink
/// tiše přepsal a uživatel přišel o rozcvičené série.
Future<void> startRoutineWorkout(
  BuildContext context,
  WidgetRef ref,
  Routine routine,
) async {
  final running = ref.read(activeWorkoutProvider);
  if (running != null) {
    final choice = await showDialog<_RunningChoice>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.workoutRunningTitle),
        content: Text(
          'Právě běží trénink „${running.routineName}". '
          'Nový trénink ho zahodí.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, _RunningChoice.discard),
            child: const Text(AppStrings.discardAndStart),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, _RunningChoice.resume),
            child: const Text(AppStrings.resumeWorkout),
          ),
        ],
      ),
    );
    if (!context.mounted || choice == null) return;
    if (choice == _RunningChoice.resume) {
      await context.push('/workout/${running.sessionId}');
      return;
    }
    ref.read(activeWorkoutProvider.notifier).clear();
  }

  final user = ref.read(currentUserProvider);
  if (user == null) return;

  try {
    final start = await ref.read(startWorkoutProvider.future);
    final state = await start(userId: user.id, routine: routine);
    ref.read(activeWorkoutProvider.notifier).init(state);
    if (context.mounted) await context.push('/workout/${state.sessionId}');
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ErrorView.messageFor(e))),
    );
  }
}

enum _RunningChoice { resume, discard }
