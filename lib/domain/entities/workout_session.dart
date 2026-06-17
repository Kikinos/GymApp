/// Completed or in-progress workout session.
class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.userId,
    this.routineId,
    required this.routineName,
    required this.startedAt,
    this.finishedAt,
    this.durationSeconds,
    this.notes,
    this.setCount = 0,
  });

  final String id;
  final String userId;
  final String? routineId;
  final String routineName;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final int? durationSeconds;
  final String? notes;
  final int setCount;

  WorkoutSession copyWith({
    String? id,
    String? userId,
    String? routineId,
    String? routineName,
    DateTime? startedAt,
    DateTime? finishedAt,
    int? durationSeconds,
    String? notes,
    int? setCount,
  }) {
    return WorkoutSession(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      routineId: routineId ?? this.routineId,
      routineName: routineName ?? this.routineName,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      notes: notes ?? this.notes,
      setCount: setCount ?? this.setCount,
    );
  }
}

/// A single logged set during a workout.
class LoggedSet {
  const LoggedSet({
    required this.id,
    required this.sessionId,
    required this.exerciseId,
    required this.exerciseName,
    required this.setNumber,
    required this.reps,
    this.weight,
    this.rpe,
    this.loggedAt,
  });

  final String id;
  final String sessionId;
  final String exerciseId;
  final String exerciseName;
  final int setNumber;
  final int reps;
  final double? weight;
  final int? rpe;
  final DateTime? loggedAt;

  LoggedSet copyWith({
    String? id,
    String? sessionId,
    String? exerciseId,
    String? exerciseName,
    int? setNumber,
    int? reps,
    double? weight,
    int? rpe,
    DateTime? loggedAt,
  }) {
    return LoggedSet(
      id: id ?? this.id,
      sessionId: sessionId ?? this.sessionId,
      exerciseId: exerciseId ?? this.exerciseId,
      exerciseName: exerciseName ?? this.exerciseName,
      setNumber: setNumber ?? this.setNumber,
      reps: reps ?? this.reps,
      weight: weight ?? this.weight,
      rpe: rpe ?? this.rpe,
      loggedAt: loggedAt ?? this.loggedAt,
    );
  }
}

/// Personal record for an exercise.
class PersonalRecord {
  const PersonalRecord({
    required this.id,
    required this.userId,
    required this.exerciseId,
    required this.exerciseName,
    this.maxWeight,
    this.maxReps,
    required this.achievedAt,
  });

  final String id;
  final String userId;
  final String exerciseId;
  final String exerciseName;
  final double? maxWeight;
  final int? maxReps;
  final DateTime achievedAt;
}
