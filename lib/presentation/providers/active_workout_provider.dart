import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/active_workout.dart';
import '../../domain/entities/workout_session.dart';
import '../../domain/usecases/check_personal_record.dart';
import 'dependency_providers.dart';
import 'settings_provider.dart';

/// Active workout state notifier.
class ActiveWorkoutNotifier extends StateNotifier<ActiveWorkoutState?> {
  ActiveWorkoutNotifier(this._ref) : super(null);

  final Ref _ref;
  Timer? _elapsedTimer;
  Timer? _restTimer;
  Timer? _autosaveTimer;
  final _uuid = const Uuid();

  void init(ActiveWorkoutState initial) {
    state = initial;
    _startElapsedTimer();
    _startAutosave();
  }

  void restore(ActiveWorkoutState restored) {
    state = restored;
    _startElapsedTimer();
    _startAutosave();
  }

  void _startElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state == null) return;
      state = state!.copyWith(elapsedSeconds: state!.elapsedSeconds + 1);
    });
  }

  void _startAutosave() {
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      _saveDraft();
    });
  }

  Future<void> _saveDraft() async {
    if (state == null) return;
    final saveDraft = await _ref.read(saveWorkoutDraftProvider.future);
    await saveDraft(state!);
  }

  void toggleExerciseExpanded(int index) {
    if (state == null) return;
    final exercises = [...state!.exercises];
    exercises[index] = exercises[index].copyWith(
      isExpanded: !exercises[index].isExpanded,
    );
    state = state!.copyWith(exercises: exercises);
  }

  void updateSet({
    required int exerciseIndex,
    required int setIndex,
    int? reps,
    double? weight,
  }) {
    if (state == null) return;
    final exercises = [...state!.exercises];
    final sets = [...exercises[exerciseIndex].sets];
    sets[setIndex] = sets[setIndex].copyWith(
      reps: reps ?? sets[setIndex].reps,
      weight: weight ?? sets[setIndex].weight,
    );
    exercises[exerciseIndex] = exercises[exerciseIndex].copyWith(sets: sets);
    state = state!.copyWith(exercises: exercises);
  }

  Future<void> completeSet({
    required int exerciseIndex,
    required int setIndex,
  }) async {
    if (state == null) return;
    final exercises = [...state!.exercises];
    final sets = [...exercises[exerciseIndex].sets];
    final set = sets[setIndex];

    if (set.isCompleted) {
      sets[setIndex] = set.copyWith(isCompleted: false, isNewPr: false);
    } else {
      HapticFeedback.lightImpact();
      sets[setIndex] = set.copyWith(isCompleted: true);

      final user = _ref.read(currentUserProvider);
      if (user != null) {
        final repo = await _ref.read(workoutRepositoryProvider.future);
        final pr = await repo.getPersonalRecord(
          user.id,
          exercises[exerciseIndex].exerciseId,
        );
        final checker = _ref.read(checkPersonalRecordProvider);
        final loggedSet = LoggedSet(
          id: set.id,
          sessionId: state!.sessionId,
          exerciseId: exercises[exerciseIndex].exerciseId,
          exerciseName: exercises[exerciseIndex].exerciseName,
          setNumber: set.setNumber,
          reps: set.reps,
          weight: set.weight,
        );
        if (checker(set: loggedSet, currentPr: pr)) {
          sets[setIndex] = sets[setIndex].copyWith(isNewPr: true);
          HapticFeedback.heavyImpact();
          state = state!.copyWith(
            newPrSetIds: {...state!.newPrSetIds, set.id},
          );
        }
      }

      _startRestTimer();
    }

    exercises[exerciseIndex] = exercises[exerciseIndex].copyWith(sets: sets);
    state = state!.copyWith(exercises: exercises);
    _saveDraft();
  }

  void addSet(int exerciseIndex) {
    if (state == null) return;
    final exercises = [...state!.exercises];
    final sets = [...exercises[exerciseIndex].sets];
    final lastSet = sets.isNotEmpty ? sets.last : null;
    sets.add(ActiveSet(
      id: _uuid.v4(),
      setNumber: sets.length + 1,
      reps: lastSet?.reps ?? 10,
      weight: lastSet?.weight,
    ));
    exercises[exerciseIndex] = exercises[exerciseIndex].copyWith(sets: sets);
    state = state!.copyWith(exercises: exercises);
  }

  void nextExercise() {
    if (state == null) return;
    final next = (state!.currentExerciseIndex + 1).clamp(
      0,
      state!.exercises.length - 1,
    );
    state = state!.copyWith(currentExerciseIndex: next);
  }

  void _startRestTimer() {
    final settings = _ref.read(settingsProvider).value ?? const AppSettings();
    final duration = settings.defaultRestSeconds;
    state = state!.copyWith(
      restTimer: RestTimerState(
        secondsLeft: duration,
        isRunning: true,
        defaultDuration: duration,
      ),
    );

    _restTimer?.cancel();
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state == null) {
        timer.cancel();
        return;
      }
      final rest = state!.restTimer;
      if (rest.secondsLeft <= 1) {
        timer.cancel();
        _onRestComplete();
        state = state!.copyWith(
          restTimer: rest.copyWith(secondsLeft: 0, isRunning: false),
        );
      } else {
        state = state!.copyWith(
          restTimer: rest.copyWith(secondsLeft: rest.secondsLeft - 1),
        );
      }
    });
  }

  Future<void> _onRestComplete() async {
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await HapticFeedback.heavyImpact();

    final notification = _ref.read(notificationServiceProvider);
    await notification.showRestTimerComplete();
  }

  void adjustRest(int delta) {
    if (state == null) return;
    final rest = state!.restTimer;
    state = state!.copyWith(
      restTimer: rest.copyWith(
        secondsLeft: (rest.secondsLeft + delta).clamp(0, 600),
      ),
    );
  }

  void resetRest() {
    if (state == null) return;
    _restTimer?.cancel();
    final duration = state!.restTimer.defaultDuration;
    state = state!.copyWith(
      restTimer: RestTimerState(defaultDuration: duration),
    );
  }

  void skipRest() {
    _restTimer?.cancel();
    if (state == null) return;
    state = state!.copyWith(
      restTimer: state!.restTimer.copyWith(secondsLeft: 0, isRunning: false),
    );
  }

  void startRestManually() => _startRestTimer();

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _restTimer?.cancel();
    _autosaveTimer?.cancel();
    super.dispose();
  }
}

final activeWorkoutProvider =
    StateNotifierProvider<ActiveWorkoutNotifier, ActiveWorkoutState?>((ref) {
  return ActiveWorkoutNotifier(ref);
});
