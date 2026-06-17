import 'package:cached_network_image/cached_network_image.dart';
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
          TextButton(
            onPressed: _finishWorkout,
            child: const Text(AppStrings.finishWorkout),
          ),
        ],
      ),
      body: Column(
        children: [
          if (state.restTimer.isRunning || state.restTimer.secondsLeft > 0)
            RestTimerWidget(
              restTimer: state.restTimer,
              onAdjust: (d) => ref.read(activeWorkoutProvider.notifier).adjustRest(d),
              onReset: () => ref.read(activeWorkoutProvider.notifier).resetRest(),
              onSkip: () => ref.read(activeWorkoutProvider.notifier).skipRest(),
            ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: state.exercises.length,
              itemBuilder: (context, index) {
                return ExerciseCard(
                  exercise: state.exercises[index],
                  exerciseIndex: index,
                  useLbs: useLbs,
                  newPrSetIds: state.newPrSetIds,
                  onToggleExpanded: () =>
                      ref.read(activeWorkoutProvider.notifier).toggleExerciseExpanded(index),
                  onCompleteSet: (setIndex) => ref
                      .read(activeWorkoutProvider.notifier)
                      .completeSet(exerciseIndex: index, setIndex: setIndex),
                  onUpdateSet: (setIndex, reps, weight) => ref
                      .read(activeWorkoutProvider.notifier)
                      .updateSet(
                        exerciseIndex: index,
                        setIndex: setIndex,
                        reps: reps,
                        weight: weight,
                      ),
                  onAddSet: () =>
                      ref.read(activeWorkoutProvider.notifier).addSet(index),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
