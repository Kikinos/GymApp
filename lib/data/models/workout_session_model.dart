import '../../domain/entities/workout_session.dart';

/// Workout session data model.
class WorkoutSessionModel {
  const WorkoutSessionModel({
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

  factory WorkoutSessionModel.fromJson(Map<String, dynamic> json) {
    return WorkoutSessionModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      routineId: json['routine_id'] as String?,
      routineName: json['routine_name'] as String,
      startedAt: DateTime.parse(json['started_at'] as String),
      finishedAt: json['finished_at'] != null
          ? DateTime.parse(json['finished_at'] as String)
          : null,
      durationSeconds: json['duration_seconds'] as int?,
      notes: json['notes'] as String?,
      setCount: _parseSetCount(json['logged_sets']),
    );
  }

  /// Počet sérií z vnořeného `logged_sets(count)`.
  ///
  /// PostgREST vrací agregaci jako `[{"count": 12}]`. Bez vnořeného selectu
  /// (detail tréninku, odpověď RPC) klíč chybí a počet je 0.
  static int _parseSetCount(Object? loggedSets) {
    if (loggedSets is! List || loggedSets.isEmpty) return 0;
    final first = loggedSets.first;
    if (first is Map && first['count'] is num) {
      return (first['count'] as num).toInt();
    }
    return loggedSets.length;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'routine_id': routineId,
        'routine_name': routineName,
        // Do timestamptz vždy v UTC — místní čas bez zóny by Postgres
        // vyložil jako UTC a čas by byl posunutý o 1–2 hodiny.
        'started_at': startedAt.toUtc().toIso8601String(),
        if (finishedAt != null)
          'finished_at': finishedAt!.toUtc().toIso8601String(),
        if (durationSeconds != null) 'duration_seconds': durationSeconds,
        if (notes != null) 'notes': notes,
      };

  WorkoutSession toEntity() => WorkoutSession(
        id: id,
        userId: userId,
        routineId: routineId,
        routineName: routineName,
        startedAt: startedAt,
        finishedAt: finishedAt,
        durationSeconds: durationSeconds,
        notes: notes,
        setCount: setCount,
      );
}

/// Logged set data model.
class LoggedSetModel {
  const LoggedSetModel({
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
  final int exerciseOrder;
  final DateTime? loggedAt;

  factory LoggedSetModel.fromJson(Map<String, dynamic> json) {
    return LoggedSetModel(
      id: json['id'] as String,
      sessionId: json['session_id'] as String,
      exerciseId: json['exercise_id'] as String,
      exerciseName: json['exercise_name'] as String,
      setNumber: json['set_number'] as int,
      reps: json['reps'] as int,
      weight: (json['weight'] as num?)?.toDouble(),
      exerciseOrder: json['exercise_order'] as int? ?? 0,
      loggedAt: json['logged_at'] != null
          ? DateTime.parse(json['logged_at'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'session_id': sessionId,
        'exercise_id': exerciseId,
        'exercise_name': exerciseName,
        'set_number': setNumber,
        'reps': reps,
        if (weight != null) 'weight': weight,
        'exercise_order': exerciseOrder,
        if (loggedAt != null) 'logged_at': loggedAt!.toUtc().toIso8601String(),
      };

  LoggedSet toEntity() => LoggedSet(
        id: id,
        sessionId: sessionId,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        setNumber: setNumber,
        reps: reps,
        weight: weight,
        exerciseOrder: exerciseOrder,
        loggedAt: loggedAt,
      );

  factory LoggedSetModel.fromEntity(LoggedSet entity) {
    return LoggedSetModel(
      id: entity.id,
      sessionId: entity.sessionId,
      exerciseId: entity.exerciseId,
      exerciseName: entity.exerciseName,
      setNumber: entity.setNumber,
      reps: entity.reps,
      weight: entity.weight,
      exerciseOrder: entity.exerciseOrder,
      loggedAt: entity.loggedAt,
    );
  }
}

/// Personal record data model.
class PersonalRecordModel {
  const PersonalRecordModel({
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
  final double? weight;
  final int? reps;
  final double? estimated1rm;
  final String? sessionId;
  final DateTime achievedAt;

  factory PersonalRecordModel.fromJson(Map<String, dynamic> json) {
    return PersonalRecordModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      exerciseId: json['exercise_id'] as String,
      exerciseName: json['exercise_name'] as String,
      weight: (json['weight'] as num?)?.toDouble(),
      reps: json['reps'] as int?,
      estimated1rm: (json['estimated_1rm'] as num?)?.toDouble(),
      sessionId: json['session_id'] as String?,
      achievedAt: DateTime.parse(json['achieved_at'] as String),
    );
  }

  PersonalRecord toEntity() => PersonalRecord(
        id: id,
        userId: userId,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        weight: weight,
        reps: reps,
        estimated1rm: estimated1rm,
        sessionId: sessionId,
        achievedAt: achievedAt,
      );
}
