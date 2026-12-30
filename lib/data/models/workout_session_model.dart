import 'package:gym_log/domain/entities/workout_session.dart';

/// Workout session data model.
class WorkoutSessionModel {
  const WorkoutSessionModel({
    required this.id,
    required this.userId,
    required this.routineName,
    required this.startedAt,
    this.routineId,
    this.finishedAt,
    this.durationSeconds,
    this.notes,
    this.setCount = 0,
  });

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
      setCount: _parseSetCount(json['workout_exercises']),
    );
  }

  final String id;
  final String userId;
  final String? routineId;
  final String routineName;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final int? durationSeconds;
  final String? notes;
  final int setCount;

  /// Počet sérií z vnořeného `workout_exercises(logged_sets(count))`.
  ///
  /// PostgREST vrací pro každý cvik agregaci jako
  /// `{"logged_sets": [{"count": 3}]}`, počty se sečtou. Bez vnořeného
  /// selectu (detail tréninku, odpověď RPC) klíč chybí a počet je 0.
  static int _parseSetCount(Object? exercises) {
    if (exercises is! List) return 0;
    var total = 0;
    for (final exercise in exercises) {
      if (exercise is! Map) continue;
      final sets = exercise['logged_sets'];
      if (sets is! List || sets.isEmpty) continue;
      final first = sets.first;
      total += first is Map && first['count'] is num
          ? (first['count'] as num).toInt()
          : sets.length;
    }
    return total;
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

/// Odcvičená série (`logged_sets`).
class LoggedSetModel {
  const LoggedSetModel({
    required this.id,
    required this.setNumber,
    required this.reps,
    this.weight,
    this.loggedAt,
  });

  factory LoggedSetModel.fromJson(Map<String, dynamic> json) {
    return LoggedSetModel(
      id: json['id'] as String,
      setNumber: json['set_number'] as int,
      reps: json['reps'] as int,
      weight: (json['weight'] as num?)?.toDouble(),
      loggedAt: json['logged_at'] != null
          ? DateTime.parse(json['logged_at'] as String)
          : null,
    );
  }

  final String id;
  final int setNumber;
  final int reps;
  final double? weight;
  final DateTime? loggedAt;

  LoggedSet toEntity() => LoggedSet(
        id: id,
        setNumber: setNumber,
        reps: reps,
        weight: weight,
        loggedAt: loggedAt,
      );
}

/// Cvik v uloženém tréninku (`workout_exercises`) s vnořenými sériemi.
class WorkoutExerciseModel {
  const WorkoutExerciseModel({
    required this.id,
    required this.position,
    required this.exerciseId,
    required this.exerciseName,
    this.sets = const [],
  });

  /// Řádek `workout_exercises` s vnořeným `logged_sets(*)`.
  ///
  /// Série se seřadí podle čísla i tady — pořadí vnořeného výběru
  /// nemusí server dodržet, když se v dotazu neuvede.
  factory WorkoutExerciseModel.fromJson(Map<String, dynamic> json) {
    final sets = (json['logged_sets'] as List<dynamic>? ?? const [])
        .map((e) => LoggedSetModel.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
    return WorkoutExerciseModel(
      id: json['id'] as String,
      position: json['position'] as int? ?? 0,
      exerciseId: json['exercise_id'] as String,
      exerciseName: json['exercise_name'] as String,
      sets: sets,
    );
  }

  final String id;
  final int position;
  final String exerciseId;
  final String exerciseName;
  final List<LoggedSetModel> sets;

  /// Položka parametru `p_exercises` pro RPC `finish_workout`.
  ///
  /// Pořadí cviků i čísla sérií určí databáze podle pozice v poli.
  static Map<String, dynamic> toRpcJson(WorkoutExercise exercise) => {
        'exercise_id': exercise.exerciseId,
        'exercise_name': exercise.exerciseName,
        'sets': [
          for (final set in exercise.sets)
            {
              'reps': set.reps,
              if (set.weight != null) 'weight': set.weight,
              // Do timestamptz vždy v UTC.
              if (set.loggedAt != null)
                'logged_at': set.loggedAt!.toUtc().toIso8601String(),
            },
        ],
      };

  WorkoutExercise toEntity() => WorkoutExercise(
        id: id,
        position: position,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        sets: sets.map((s) => s.toEntity()).toList(),
      );
}

/// Položka historie cviku: `workout_exercises` s vnořeným tréninkem.
class ExerciseHistoryEntryModel {
  const ExerciseHistoryEntryModel({
    required this.sessionId,
    required this.routineName,
    required this.startedAt,
    required this.exercise,
  });

  factory ExerciseHistoryEntryModel.fromJson(Map<String, dynamic> json) {
    final session = json['workout_sessions'] as Map<String, dynamic>;
    return ExerciseHistoryEntryModel(
      sessionId: json['session_id'] as String,
      routineName: session['routine_name'] as String,
      startedAt: DateTime.parse(session['started_at'] as String),
      exercise: WorkoutExerciseModel.fromJson(json),
    );
  }

  final String sessionId;
  final String routineName;
  final DateTime startedAt;
  final WorkoutExerciseModel exercise;

  ExerciseHistoryEntry toEntity() => ExerciseHistoryEntry(
        sessionId: sessionId,
        routineName: routineName,
        startedAt: startedAt,
        exercise: exercise.toEntity(),
      );
}

/// Personal record data model.
class PersonalRecordModel {
  const PersonalRecordModel({
    required this.id,
    required this.userId,
    required this.exerciseId,
    required this.exerciseName,
    required this.achievedAt,
    this.weight,
    this.reps,
    this.estimated1rm,
    this.sessionId,
  });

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

  final String id;
  final String userId;
  final String exerciseId;
  final String exerciseName;
  final double? weight;
  final int? reps;
  final double? estimated1rm;
  final String? sessionId;
  final DateTime achievedAt;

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
