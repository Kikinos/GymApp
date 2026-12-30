import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/presentation/providers/active_workout_provider.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/widgets/error_view.dart';

/// Nabídne obnovení nedokončeného tréninku uloženého jako koncept.
///
/// Vrací true, když se trénink obnovil, false, když ho uživatel zahodil,
/// a null, když žádný koncept není (nebo už trénink běží). Volá se při
/// startu aplikace i před spuštěním nového tréninku — jinak by koncept po
/// zabití aplikace nešel obnovit a autosave nového tréninku by ho přepsal.
Future<bool?> offerDraftRestore(BuildContext context, WidgetRef ref) async {
  if (ref.read(activeWorkoutProvider) != null) return null;
  final restore = await ref.read(restoreWorkoutDraftProvider.future);
  final draft = await restore();
  if (draft == null || !context.mounted) return null;
  if (ref.read(activeWorkoutProvider) != null) return null;

  while (true) {
    final shouldRestore = await showDialog<bool>(
      context: context,
      // Klepnutí vedle dialogu nesmí koncept smazat.
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.restoreDraft),
        content: Text(
          '${AppStrings.restoreDraftMessage}\n\n'
          '„${draft.state.routineName}“',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.discard),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(AppStrings.restore),
          ),
        ],
      ),
    );
    if (!context.mounted) return null;
    if (shouldRestore ?? false) {
      ref.read(activeWorkoutProvider.notifier).restore(draft.state);
      return true;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.discardWorkoutTitle),
        content: const Text(AppStrings.discardWorkoutBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(AppStrings.discard),
          ),
        ],
      ),
    );
    if (!context.mounted) return null;
    if (confirmed ?? false) break;
  }

  // Pauza z odmítnutého konceptu mohla mít naplánovanou notifikaci.
  unawaited(ref.read(notificationServiceProvider).cancelRestEnd());
  final repo = await ref.read(workoutRepositoryProvider.future);
  await repo.clearDraft();
  return false;
}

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
          'Právě běží trénink „${running.routineName}“. '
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
    // Smaže i koncept — jinak by se zahozený trénink po restartu
    // aplikace nabídl k obnovení.
    try {
      await ref.read(activeWorkoutProvider.notifier).discard();
    } catch (_) {
      // Koncept stejně přepíše autosave nového tréninku.
    }
    if (!context.mounted) return;
  } else {
    final restored = await offerDraftRestore(context, ref);
    if (!context.mounted) return;
    if (restored ?? false) {
      final state = ref.read(activeWorkoutProvider);
      if (state != null) await context.push('/workout/${state.sessionId}');
      return;
    }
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
