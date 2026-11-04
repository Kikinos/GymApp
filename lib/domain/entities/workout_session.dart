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
    this.exerciseOrder = 0,
    this.loggedAt,
  });

  final String id;
  final String sessionId;
  final String exerciseId;
  final String exerciseName;
  final int setNumber;
  final int reps;
  final double? weight;

  /// Pořadí cviku v tréninku — detail podle něj řadí série.
  final int exerciseOrder;
  final DateTime? loggedAt;

  LoggedSet copyWith({
    String? id,
    String? sessionId,
    String? exerciseId,
    String? exerciseName,
    int? setNumber,
    int? reps,
    double? weight,
    int? exerciseOrder,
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
      exerciseOrder: exerciseOrder ?? this.exerciseOrder,
      loggedAt: loggedAt ?? this.loggedAt,
    );
  }
}

/// Osobní rekord cviku: série s nejvyšším odhadem 1RM.
///
/// [weight] a [reps] jsou váha a opakování téže (rekordní) série, ne dvě
/// nezávislá maxima. U cviků bez váhy je [estimated1rm] null a rekordem
/// je série s nejvíce opakováními.
class PersonalRecord {
  const PersonalRecord({
    required this.id,
    required this.userId,
    required this.exerciseId,
    required this.exerciseName,
    this.weight,
    this.reps,
    this.estimated1rm,
    this.sessionId,
    required this.achievedAt,
  });

  final String id;
  final String userId;
  final String exerciseId;
  final String exerciseName;

  /// Váha rekordní série v kg; null u cviků bez váhy.
  final double? weight;

  /// Opakování rekordní série.
  final int? reps;
  final double? estimated1rm;

  /// Trénink, ve kterém rekord padl.
  final String? sessionId;
  final DateTime achievedAt;
}
