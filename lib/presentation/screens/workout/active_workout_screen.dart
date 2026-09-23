import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../providers/active_workout_provider.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/history_provider.dart';
import '../../providers/settings_provider.dart';
import 'widgets/exercise_card.dart';
import 'widgets/rest_timer_widget.dart';
import 'widgets/workout_summary_sheet.dart';

/// Active workout fullscreen screen.
class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  const ActiveWorkoutScreen({required this.sessionId, super.key});

  final String sessionId;

  @override
  ConsumerState<ActiveWorkoutScreen> createState() => _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends ConsumerState<ActiveWorkoutScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkDraftRestore();
  }

  Future<void> _checkDraftRestore() async {
    final state = ref.read(activeWorkoutProvider);
    if (state != null) return;

    final restore = await ref.read(restoreWorkoutDraftProvider.future);
    final draft = await restore();
    if (draft == null || !mounted) return;

    final shouldRestore = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.restoreDraft),
        content: const Text(AppStrings.restoreDraftMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Obnovit'),
          ),
        ],
      ),
    );

    if (shouldRestore == true) {
      ref.read(activeWorkoutProvider.notifier).restore(draft.state);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      final workout = ref.read(activeWorkoutProvider);
      if (workout != null) {
        ref.read(saveWorkoutDraftProvider.future).then((save) => save(workout));
      }
    }
  }

  Future<void> _finishWorkout() async {
    final state = ref.read(activeWorkoutProvider);
    if (state == null) return;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => WorkoutSummarySheet(state: state),
    );

    if (confirmed != true || !mounted) return;

    final finish = await ref.read(finishWorkoutProvider.future);
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    await finish(state: state, userId: user.id);

    ref.read(activeWorkoutProvider.notifier).state = null;
    ref.invalidate(workoutHistoryProvider);

    if (mounted) context.go('/home');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(activeWorkoutProvider);
    final settings = ref.watch(settingsProvider);

    if (state == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final useLbs = settings.value?.useLbs ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(state.routineName, style: Theme.of(context).textTheme.titleMedium),
            Text(
              formatDurationHms(state.elapsedSeconds),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(
              onPressed: _finishWorkout,
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              ),
              child: const Text(AppStrings.finishWorkout),
            ),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final showRest =
              state.restTimer.isRunning || state.restTimer.secondsLeft > 0;
          final rest = showRest
              ? RestTimerWidget(
                  restTimer: state.restTimer,
                  onAdjust: (d) =>
                      ref.read(activeWorkoutProvider.notifier).adjustRest(d),
                  onReset: () =>
                      ref.read(activeWorkoutProvider.notifier).resetRest(),
                  onSkip: () =>
                      ref.read(activeWorkoutProvider.notifier).skipRest(),
                )
              : null;
          final exercises = _ExerciseList(
            itemCount: state.exercises.length,
            itemBuilder: (index) => ExerciseCard(
              exercise: state.exercises[index],
              exerciseIndex: index,
              useLbs: useLbs,
              newPrSetIds: state.newPrSetIds,
              onToggleExpanded: () => ref
                  .read(activeWorkoutProvider.notifier)
                  .toggleExerciseExpanded(index),
              onCompleteSet: (setIndex) => ref
                  .read(activeWorkoutProvider.notifier)
                  .completeSet(exerciseIndex: index, setIndex: setIndex),
              onUpdateSet: (setIndex, reps, weight) =>
                  ref.read(activeWorkoutProvider.notifier).updateSet(
                        exerciseIndex: index,
                        setIndex: setIndex,
                        reps: reps,
                        weight: weight,
                      ),
              onAddSet: () =>
                  ref.read(activeWorkoutProvider.notifier).addSet(index),
            ),
          );

          final wide = constraints.maxWidth >= 900 && rest != null;
          if (wide) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 280, child: rest),
                  const SizedBox(width: 16),
                  Expanded(child: exercises),
                ],
              ),
            );
          }

          return Column(
            children: [
              if (rest != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: rest,
                    ),
                  ),
                ),
              Expanded(child: exercises),
            ],
          );
        },
      ),
    );
  }
}

class _ExerciseList extends StatelessWidget {
  const _ExerciseList({
    required this.itemCount,
    required this.itemBuilder,
  });

  final int itemCount;
  final Widget Function(int index) itemBuilder;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          itemCount: itemCount,
          itemBuilder: (context, index) => itemBuilder(index),
        ),
      ),
    );
  }
}
