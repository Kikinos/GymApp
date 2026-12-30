import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/domain/entities/workout_session.dart';

/// A set row in an active workout.
class ActiveSet {
  const ActiveSet({
    required this.id,
    required this.setNumber,
    required this.reps,
    this.weight,
    this.isCompleted = false,
    this.completedAt,
    this.previousBest,
    this.isNewPr = false,
  });

  final String id;
  final int setNumber;
  final int reps;
  final double? weight;
  final bool isCompleted;

  /// Kdy uživatel sérii odškrtl — ukládá se jako `logged_sets.logged_at`.
  final DateTime? completedAt;
  final String? previousBest;
  final bool isNewPr;

  /// Odškrtne sérii jako hotovou a zapamatuje si čas.
  ActiveSet markCompleted(DateTime at) => copyWith(
        isCompleted: true,
        completedAt: at,
      );

  /// Vrátí sérii mezi nedokončené (bez času a příznaku rekordu).
  ActiveSet markUncompleted() => ActiveSet(
        id: id,
        setNumber: setNumber,
        reps: reps,
        weight: weight,
        previousBest: previousBest,
      );

  /// [clearWeight] nastaví sérii „bez váhy“ (cvik s vlastní vahou);
  /// samotné `weight: null` váhu nemění.
  ActiveSet copyWith({
    String? id,
    int? setNumber,
    int? reps,
    double? weight,
    bool clearWeight = false,
    bool? isCompleted,
    DateTime? completedAt,
    String? previousBest,
    bool? isNewPr,
  }) {
    return ActiveSet(
      id: id ?? this.id,
      setNumber: setNumber ?? this.setNumber,
      reps: reps ?? this.reps,
      weight: clearWeight ? null : (weight ?? this.weight),
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      previousBest: previousBest ?? this.previousBest,
      isNewPr: isNewPr ?? this.isNewPr,
    );
  }
}

/// An exercise block in an active workout.
class ActiveExercise {
  const ActiveExercise({
    required this.id,
    required this.exerciseId,
    required this.exerciseName,
    this.exerciseGifUrl,
    this.note,
    this.noteDirty = false,
    this.sets = const [],
    this.isExpanded = false,
  });

  /// Identita bloku v tréninku. Stejný cvik může být v tréninku dvakrát,
  /// proto nestačí [exerciseId]. U cviků z rutiny je to ID
  /// `routine_exercises`, podle něj se změny dají propsat zpět do rutiny.
  final String id;
  final String exerciseId;
  final String exerciseName;
  final String? exerciseGifUrl;

  /// Poznámka uživatele k tomuto cviku (tabulka `exercise_notes`) — stejná
  /// ve všech trénincích. `null` = zatím nenačtená, '' = bez poznámky.
  final String? note;

  /// Poznámka byla během tréninku upravena a ještě není uložená na serveru.
  final bool noteDirty;
  final List<ActiveSet> sets;
  final bool isExpanded;

  ActiveExercise copyWith({
    String? id,
    String? exerciseId,
    String? exerciseName,
    String? exerciseGifUrl,
    String? note,
    bool? noteDirty,
    List<ActiveSet>? sets,
    bool? isExpanded,
  }) {
    return ActiveExercise(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      exerciseName: exerciseName ?? this.exerciseName,
      exerciseGifUrl: exerciseGifUrl ?? this.exerciseGifUrl,
      note: note ?? this.note,
      noteDirty: noteDirty ?? this.noteDirty,
      sets: sets ?? this.sets,
      isExpanded: isExpanded ?? this.isExpanded,
    );
  }
}

/// Rest timer state.
class RestTimerState {
  const RestTimerState({
    this.secondsLeft = 0,
    this.isRunning = false,
    this.defaultDuration = 90,
    this.endsAt,
  });

  final int secondsLeft;
  final bool isRunning;
  final int defaultDuration;

  /// Kdy pauza skončí. Zbývající čas se počítá z něj, ne odečítáním
  /// sekund — časovač v aplikaci na pozadí neběží.
  final DateTime? endsAt;

  RestTimerState copyWith({
    int? secondsLeft,
    bool? isRunning,
    int? defaultDuration,
    DateTime? endsAt,
  }) {
    return RestTimerState(
      secondsLeft: secondsLeft ?? this.secondsLeft,
      isRunning: isRunning ?? this.isRunning,
      defaultDuration: defaultDuration ?? this.defaultDuration,
      endsAt: endsAt ?? this.endsAt,
    );
  }
}

/// Celé sekundy do [endsAt] (zaokrouhleno nahoru), nejméně 0.
int restSecondsLeft(DateTime endsAt, DateTime now) {
  final ms = endsAt.difference(now).inMilliseconds;
  if (ms <= 0) return 0;
  return (ms / 1000).ceil();
}

/// Full active workout state.
class ActiveWorkoutState {
  const ActiveWorkoutState({
    required this.sessionId,
    required this.routineId,
    required this.routineName,
    required this.startedAt,
    this.elapsedSeconds = 0,
    this.exercises = const [],
    this.restTimer = const RestTimerState(),
    this.currentExerciseIndex = 0,
    this.newPrSetIds = const {},
    this.isFinished = false,
  });

  final String sessionId;
  final String routineId;
  final String routineName;
  final DateTime startedAt;
  final int elapsedSeconds;
  final List<ActiveExercise> exercises;
  final RestTimerState restTimer;
  final int currentExerciseIndex;
  final Set<String> newPrSetIds;
  final bool isFinished;

  ActiveWorkoutState copyWith({
    String? sessionId,
    String? routineId,
    String? routineName,
    DateTime? startedAt,
    int? elapsedSeconds,
    List<ActiveExercise>? exercises,
    RestTimerState? restTimer,
    int? currentExerciseIndex,
    Set<String>? newPrSetIds,
    bool? isFinished,
  }) {
    return ActiveWorkoutState(
      sessionId: sessionId ?? this.sessionId,
      routineId: routineId ?? this.routineId,
      routineName: routineName ?? this.routineName,
      startedAt: startedAt ?? this.startedAt,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      exercises: exercises ?? this.exercises,
      restTimer: restTimer ?? this.restTimer,
      currentExerciseIndex: currentExerciseIndex ?? this.currentExerciseIndex,
      newPrSetIds: newPrSetIds ?? this.newPrSetIds,
      isFinished: isFinished ?? this.isFinished,
    );
  }

  int get completedSetCount => exercises.fold(
        0,
        (sum, e) => sum + e.sets.where((s) => s.isCompleted).length,
      );

  /// Cviky s odškrtnutými sériemi k uložení, v pořadí na obrazovce.
  ///
  /// Nedokončené série se přeskočí a zbylé se číslují 1, 2, 3… — v historii
  /// tak nejsou díry („1, 3“). Cvik bez odškrtnuté série se neuloží.
  /// Poznámky ke cvikům se ukládají zvlášť (`exercise_notes`).
  /// Čas série je okamžik odškrtnutí; u starších konceptů bez něj
  /// [finishedAt].
  List<WorkoutExercise> toWorkoutExercises({DateTime? finishedAt}) {
    final fallbackTime = finishedAt ?? DateTime.now();
    final result = <WorkoutExercise>[];
    for (final exercise in exercises) {
      final completed = exercise.sets.where((s) => s.isCompleted);
      if (completed.isEmpty) continue;

      result.add(
        WorkoutExercise(
          exerciseId: exercise.exerciseId,
          exerciseName: exercise.exerciseName,
          position: result.length,
          sets: [
            for (final (index, set) in completed.indexed)
              LoggedSet(
                id: set.id,
                setNumber: index + 1,
                reps: set.reps,
                weight: set.weight,
                loggedAt: set.completedAt ?? fallbackTime,
              ),
          ],
        ),
      );
    }
    return result;
  }

  /// Liší se pořadí nebo složení cviků a sérií od rutiny [routine]?
  ///
  /// Porovnává se struktura (které cviky, v jakém pořadí, kolik sérií),
  /// ne odcvičené hodnoty — ty patří do historie, ne do plánu.
  bool structureDiffersFrom(Routine routine) {
    final planned = [...routine.exercises]
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    if (planned.length != exercises.length) return true;
    for (var i = 0; i < planned.length; i++) {
      final plan = planned[i];
      final actual = exercises[i];
      if (plan.id != actual.id || plan.exerciseId != actual.exerciseId) {
        return true;
      }
      if (plan.sets.length != actual.sets.length) return true;
      for (var s = 0; s < plan.sets.length; s++) {
        if (plan.sets[s].id != actual.sets[s].id) return true;
      }
    }
    return false;
  }

  /// Rutina [routine] s pořadím a složením cviků z tohoto tréninku.
  ///
  /// Série, které pocházejí z plánu rutiny, si nechají plánované hodnoty;
  /// nově přidané série převezmou hodnoty z tréninku.
  Routine applyStructureTo(Routine routine) {
    final planById = {
      for (final exercise in routine.exercises)
        for (final set in exercise.sets) set.id: set,
    };
    return routine.copyWith(
      updatedAt: DateTime.now(),
      exercises: [
        for (final (index, exercise) in exercises.indexed)
          RoutineExercise(
            id: exercise.id,
            exerciseId: exercise.exerciseId,
            exerciseName: exercise.exerciseName,
            exerciseGifUrl: exercise.exerciseGifUrl,
            orderIndex: index,
            sets: [
              for (final set in exercise.sets)
                planById[set.id] ??
                    RoutineSetPlan(
                      id: set.id,
                      reps: set.reps,
                      weight: set.weight,
                    ),
            ],
          ),
      ],
    );
  }
}

/// První nedokončená série v pořadí tréninku. `null` = vše odcvičeno.
({int exercise, int set})? nextIncompleteSet(List<ActiveExercise> exercises) {
  for (var e = 0; e < exercises.length; e++) {
    final sets = exercises[e].sets;
    for (var s = 0; s < sets.length; s++) {
      if (!sets[s].isCompleted) return (exercise: e, set: s);
    }
  }
  return null;
}

/// Serializable workout draft.
class ActiveWorkoutDraft {
  const ActiveWorkoutDraft({
    required this.state,
    required this.savedAt,
  });

  final ActiveWorkoutState state;
  final DateTime savedAt;
}

/// Profile statistics aggregate.
class ProfileStats {
  const ProfileStats({
    this.totalWorkouts = 0,
    this.totalDurationSeconds = 0,
    this.totalVolumeKg = 0,
    this.personalRecordCount = 0,
  });

  final int totalWorkouts;
  final int totalDurationSeconds;

  /// Součet váha × opakování přes všechny série.
  final double totalVolumeKg;
  final int personalRecordCount;
}

/// Extension to create ActiveExercise from RoutineExercise.
extension RoutineExerciseToActive on RoutineExercise {
  ActiveExercise toActiveExercise() {
    final activeSets = sets.asMap().entries.map((entry) {
      final plan = entry.value;
      return ActiveSet(
        id: plan.id,
        setNumber: entry.key + 1,
        reps: plan.reps ?? 0,
        weight: plan.weight,
      );
    }).toList();
    return ActiveExercise(
      id: id,
      exerciseId: exerciseId,
      exerciseName: exerciseName,
      exerciseGifUrl: exerciseGifUrl,
      sets: activeSets,
      isExpanded: true,
    );
  }
}
