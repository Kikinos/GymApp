import 'routine.dart';
import 'workout_session.dart';

/// A set row in an active workout.
class ActiveSet {
  const ActiveSet({
    required this.id,
    required this.setNumber,
    required this.reps,
    this.weight,
    this.isCompleted = false,
    this.previousBest,
    this.isNewPr = false,
  });

  final String id;
  final int setNumber;
  final int reps;
  final double? weight;
  final bool isCompleted;
  final String? previousBest;
  final bool isNewPr;

  ActiveSet copyWith({
    String? id,
    int? setNumber,
    int? reps,
    double? weight,
    bool? isCompleted,
    String? previousBest,
    bool? isNewPr,
  }) {
    return ActiveSet(
      id: id ?? this.id,
      setNumber: setNumber ?? this.setNumber,
      reps: reps ?? this.reps,
      weight: weight ?? this.weight,
      isCompleted: isCompleted ?? this.isCompleted,
      previousBest: previousBest ?? this.previousBest,
      isNewPr: isNewPr ?? this.isNewPr,
    );
  }
}

/// An exercise block in an active workout.
class ActiveExercise {
  const ActiveExercise({
    required this.exerciseId,
    required this.exerciseName,
    this.exerciseGifUrl,
    this.sets = const [],
    this.isExpanded = false,
  });

  final String exerciseId;
  final String exerciseName;
  final String? exerciseGifUrl;
  final List<ActiveSet> sets;
  final bool isExpanded;

  ActiveExercise copyWith({
    String? exerciseId,
    String? exerciseName,
    String? exerciseGifUrl,
    List<ActiveSet>? sets,
    bool? isExpanded,
  }) {
    return ActiveExercise(
      exerciseId: exerciseId ?? this.exerciseId,
      exerciseName: exerciseName ?? this.exerciseName,
      exerciseGifUrl: exerciseGifUrl ?? this.exerciseGifUrl,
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
  });

  final int secondsLeft;
  final bool isRunning;
  final int defaultDuration;

  RestTimerState copyWith({
    int? secondsLeft,
    bool? isRunning,
    int? defaultDuration,
  }) {
    return RestTimerState(
      secondsLeft: secondsLeft ?? this.secondsLeft,
      isRunning: isRunning ?? this.isRunning,
      defaultDuration: defaultDuration ?? this.defaultDuration,
    );
  }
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

  int get completedSetCount =>
      exercises.fold(0, (sum, e) => sum + e.sets.where((s) => s.isCompleted).length);

  List<LoggedSet> toLoggedSets() {
    final result = <LoggedSet>[];
    for (final exercise in exercises) {
      for (final set in exercise.sets.where((s) => s.isCompleted)) {
        result.add(
          LoggedSet(
            id: set.id,
            sessionId: sessionId,
            exerciseId: exercise.exerciseId,
            exerciseName: exercise.exerciseName,
            setNumber: set.setNumber,
            reps: set.reps,
            weight: set.weight,
            loggedAt: DateTime.now(),
          ),
        );
      }
    }
    return result;
  }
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
    this.favoriteExerciseName,
  });

  final int totalWorkouts;
  final int totalDurationSeconds;
  final String? favoriteExerciseName;
}

/// App user settings stored locally.
class AppSettings {
  const AppSettings({
    this.isDarkMode = true,
    this.useLbs = false,
    this.defaultRestSeconds = 90,
    this.morningReminderEnabled = false,
    this.morningReminderTime = '07:00',
  });

  final bool isDarkMode;
  final bool useLbs;
  final int defaultRestSeconds;
  final bool morningReminderEnabled;
  final String morningReminderTime;

  AppSettings copyWith({
    bool? isDarkMode,
    bool? useLbs,
    int? defaultRestSeconds,
    bool? morningReminderEnabled,
    String? morningReminderTime,
  }) {
    return AppSettings(
      isDarkMode: isDarkMode ?? this.isDarkMode,
      useLbs: useLbs ?? this.useLbs,
      defaultRestSeconds: defaultRestSeconds ?? this.defaultRestSeconds,
      morningReminderEnabled:
          morningReminderEnabled ?? this.morningReminderEnabled,
      morningReminderTime: morningReminderTime ?? this.morningReminderTime,
    );
  }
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
      exerciseId: exerciseId,
      exerciseName: exerciseName,
      exerciseGifUrl: exerciseGifUrl,
      sets: activeSets,
      isExpanded: true,
    );
  }
}
