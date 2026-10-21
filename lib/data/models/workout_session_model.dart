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
    var setCount = 0;
    final setsData = json['logged_sets'];
    if (setsData is List) {
      setCount = setsData.length;
    } else if (setsData is List && setsData.isNotEmpty) {
      final first = setsData.first;
      if (first is Map && first.containsKey('count')) {
        setCount = (first['count'] as int?) ?? 0;
      }
    } else if (setsData is List && setsData.isNotEmpty) {
      setCount = (setsData[0] as Map<String, dynamic>?)?['count'] as int? ?? 0;
    }

    final loggedSets = json['logged_sets'];
    if (loggedSets is List && loggedSets.isNotEmpty) {
      final countMap = loggedSets.first;
      if (countMap is Map<String, dynamic> && countMap.containsKey('count')) {
        setCount = countMap['count'] as int? ?? 0;
      }
    }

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
      setCount: setCount,
    );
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

  factory LoggedSetModel.fromJson(Map<String, dynamic> json) {
    return LoggedSetModel(
      id: json['id'] as String,
      sessionId: json['session_id'] as String,
      exerciseId: json['exercise_id'] as String,
      exerciseName: json['exercise_name'] as String,
      setNumber: json['set_number'] as int,
      reps: json['reps'] as int,
      weight: (json['weight'] as num?)?.toDouble(),
      rpe: json['rpe'] as int?,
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
        if (rpe != null) 'rpe': rpe,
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
        rpe: rpe,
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
      rpe: entity.rpe,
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

  factory PersonalRecordModel.fromJson(Map<String, dynamic> json) {
    return PersonalRecordModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      exerciseId: json['exercise_id'] as String,
      exerciseName: json['exercise_name'] as String,
      maxWeight: (json['max_weight'] as num?)?.toDouble(),
      maxReps: json['max_reps'] as int?,
      achievedAt: DateTime.parse(json['achieved_at'] as String),
    );
  }

  PersonalRecord toEntity() => PersonalRecord(
        id: id,
        userId: userId,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        maxWeight: maxWeight,
        maxReps: maxReps,
        achievedAt: achievedAt,
      );
}
