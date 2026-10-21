import 'dart:async';
import 'dart:developer' as developer;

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

  /// Okamžik, od kterého stopky počítají, podle hodin zařízení.
  ///
  /// `startedAt` ze serveru se na něj použít nedá: dokud se časy ukládaly
  /// bez časové zóny, vracel se posunutý o 1–2 hodiny do budoucnosti
  /// a stopky stály na nule.
  DateTime _clockAnchor = DateTime.now();

  void init(ActiveWorkoutState initial) {
    state = initial;
    _clockAnchor =
        DateTime.now().subtract(Duration(seconds: initial.elapsedSeconds));
    _startElapsedTimer();
    _startAutosave();
  }

  void restore(ActiveWorkoutState restored) {
    state = restored;
    // Po obnovení se má započítat i čas, kdy byla aplikace zavřená —
    // pokud je začátek tréninku věrohodný, počítá se od něj.
    final now = DateTime.now();
    final sinceStart = now.difference(restored.startedAt);
    final plausible =
        !sinceStart.isNegative && sinceStart < const Duration(hours: 12);
    _clockAnchor = plausible
        ? restored.startedAt
        : now.subtract(Duration(seconds: restored.elapsedSeconds));
    _startElapsedTimer();
    _startAutosave();
  }

  void _startElapsedTimer() {
    _elapsedTimer?.cancel();
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = state;
      if (current == null) return;
      // Čas se počítá od kotvy, ne přičítáním sekund. Systém časovač
      // v pozadí pozastaví, takže inkrementy by se ztrácely a hodinový
      // trénink by se uložil jako pár minut.
      final elapsed = DateTime.now().difference(_clockAnchor).inSeconds;
      state = current.copyWith(elapsedSeconds: elapsed < 0 ? 0 : elapsed);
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
    final set = state!.exercises[exerciseIndex].sets[setIndex];

    if (set.isCompleted) {
      // Odškrtnutí zpět musí smazat i příznak rekordu, jinak souhrn
      // tréninku hlásí PR za sérii, která nakonec nebyla dokončena.
      _updateSet(
        exerciseIndex,
        setIndex,
        (s) => s.copyWith(isCompleted: false, isNewPr: false),
      );
      state = state!.copyWith(
        newPrSetIds: {...state!.newPrSetIds}..remove(set.id),
      );
      _saveDraft();
      return;
    }

    // Série se odškrtne hned. Dotaz na rekord jde na síť a nesmí tenhle
    // zápis blokovat — offline by jinak klepnutí nedělalo vůbec nic.
    HapticFeedback.lightImpact();
    _updateSet(exerciseIndex, setIndex, (s) => s.copyWith(isCompleted: true));
    _startRestTimer();
    _saveDraft();

    await _markIfPersonalRecord(exerciseIndex, setIndex, set);
  }

  /// Přepíše jednu sérii vždy nad aktuálním stavem.
  ///
  /// Mutace přes kopii pořízenou před `await` by přepsala změny, které mezitím
  /// stihl udělat uživatel nebo jiná odpověď ze serveru.
  void _updateSet(
    int exerciseIndex,
    int setIndex,
    ActiveSet Function(ActiveSet set) transform,
  ) {
    final current = state;
    if (current == null) return;
    if (exerciseIndex >= current.exercises.length) return;

    final exercises = [...current.exercises];
    final sets = [...exercises[exerciseIndex].sets];
    if (setIndex >= sets.length) return;

    sets[setIndex] = transform(sets[setIndex]);
    exercises[exerciseIndex] = exercises[exerciseIndex].copyWith(sets: sets);
    state = current.copyWith(exercises: exercises);
  }

  Future<void> _markIfPersonalRecord(
    int exerciseIndex,
    int setIndex,
    ActiveSet set,
  ) async {
    final user = _ref.read(currentUserProvider);
    final current = state;
    if (user == null || current == null) return;
    if (exerciseIndex >= current.exercises.length) return;

    final exercise = current.exercises[exerciseIndex];
    try {
      final repo = await _ref.read(workoutRepositoryProvider.future);
      final pr = await repo.getPersonalRecord(user.id, exercise.exerciseId);
      final checker = _ref.read(checkPersonalRecordProvider);
      final loggedSet = LoggedSet(
        id: set.id,
        sessionId: current.sessionId,
        exerciseId: exercise.exerciseId,
        exerciseName: exercise.exerciseName,
        setNumber: set.setNumber,
        reps: set.reps,
        weight: set.weight,
      );
      if (!checker(set: loggedSet, currentPr: pr)) return;

      _updateSet(exerciseIndex, setIndex, (s) => s.copyWith(isNewPr: true));
      HapticFeedback.heavyImpact();
      if (state != null) {
        state = state!.copyWith(
          newPrSetIds: {...state!.newPrSetIds, set.id},
        );
      }
      _saveDraft();
    } catch (e, st) {
      // Bez sítě se rekord nezjistí. Série ale zůstává odškrtnutá.
      developer.log('PR check failed', error: e, stackTrace: st);
    }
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
    // clamp(0, -1) u rutiny bez cviků vyhodí ArgumentError.
    if (state == null || state!.exercises.isEmpty) return;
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

  /// Spustí pauzu znovu od začátku.
  ///
  /// Dřív pauzu jen zrušila — odpočet zmizel a nešel znovu spustit.
  void resetRest() {
    if (state == null) return;
    _startRestTimer();
  }

  /// Uloží rozpracovaný trénink hned, ne až při dalším autosave.
  Future<void> saveDraftNow() => _saveDraft();

  void skipRest() {
    _restTimer?.cancel();
    if (state == null) return;
    state = state!.copyWith(
      restTimer: state!.restTimer.copyWith(secondsLeft: 0, isRunning: false),
    );
  }

  void startRestManually() => _startRestTimer();

  /// Ukončí trénink a zastaví všechny časovače.
  ///
  /// Provider žije po celou dobu běhu aplikace, takže bez tohoto úklidu
  /// by časovač uplynulého času i autosave tikaly dál i po dokončení.
  void clear() {
    _elapsedTimer?.cancel();
    _restTimer?.cancel();
    _autosaveTimer?.cancel();
    state = null;
  }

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
