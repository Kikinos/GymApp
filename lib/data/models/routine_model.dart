import 'package:gym_log/domain/entities/routine.dart';

/// Routine set plan data model.
class RoutineSetPlanModel {
  const RoutineSetPlanModel({
    required this.id,
    this.reps,
    this.weight,
  });

  factory RoutineSetPlanModel.fromJson(Map<String, dynamic> json) {
    return RoutineSetPlanModel(
      id: json['id'] as String,
      reps: json['reps'] as int?,
      weight: (json['weight'] as num?)?.toDouble(),
    );
  }

  factory RoutineSetPlanModel.fromEntity(RoutineSetPlan entity) {
    return RoutineSetPlanModel(
      id: entity.id,
      reps: entity.reps,
      weight: entity.weight,
    );
  }

  final String id;
  final int? reps;
  final double? weight;

  Map<String, dynamic> toJson() => {
        'id': id,
        'reps': reps,
        'weight': weight,
      };

  RoutineSetPlan toEntity() => RoutineSetPlan(
        id: id,
        reps: reps,
        weight: weight,
      );
}

/// Routine exercise data model.
class RoutineExerciseModel {
  const RoutineExerciseModel({
    required this.id,
    required this.exerciseId,
    required this.exerciseName,
    required this.orderIndex,
    this.exerciseGifUrl,
    this.sets = const [],
  });

  factory RoutineExerciseModel.fromJson(Map<String, dynamic> json) {
    return RoutineExerciseModel(
      id: json['id'] as String,
      exerciseId: json['exercise_id'] as String,
      exerciseName: json['exercise_name'] as String,
      exerciseGifUrl: json['exercise_gif_url'] as String?,
      orderIndex: json['order_index'] as int,
      sets: _parseSets(json),
    );
  }

  factory RoutineExerciseModel.fromEntity(RoutineExercise entity) {
    return RoutineExerciseModel(
      id: entity.id,
      exerciseId: entity.exerciseId,
      exerciseName: entity.exerciseName,
      exerciseGifUrl: entity.exerciseGifUrl,
      orderIndex: entity.orderIndex,
      sets: entity.sets.map(RoutineSetPlanModel.fromEntity).toList(),
    );
  }

  final String id;
  final String exerciseId;
  final String exerciseName;
  final String? exerciseGifUrl;
  final int orderIndex;
  final List<RoutineSetPlanModel> sets;

  /// Série cviku.
  ///
  /// Ze serveru přicházejí jako řádky tabulky `routine_exercise_sets`
  /// (vnořený select), z lokální cache jako pole `sets` — ve stejném tvaru,
  /// v jakém se posílají do RPC `save_routine`. Cvik bez plánu sérií
  /// dostane jednu prázdnou, aby šel odcvičit.
  static List<RoutineSetPlanModel> _parseSets(Map<String, dynamic> json) {
    final rows = json['routine_exercise_sets'] as List<dynamic>?;
    final List<Map<String, dynamic>> setsJson;
    if (rows != null) {
      setsJson = rows.cast<Map<String, dynamic>>().toList()
        ..sort(
          (a, b) => (a['set_index'] as int).compareTo(b['set_index'] as int),
        );
    } else {
      setsJson = (json['sets'] as List<dynamic>? ?? const [])
          .cast<Map<String, dynamic>>();
    }
    if (setsJson.isEmpty) {
      return [RoutineSetPlanModel(id: '${json['id']}_set_0')];
    }
    return setsJson.map(RoutineSetPlanModel.fromJson).toList();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'exercise_id': exerciseId,
        'exercise_name': exerciseName,
        'exercise_gif_url': exerciseGifUrl,
        'order_index': orderIndex,
        'sets': sets.map((s) => s.toJson()).toList(),
      };

  RoutineExercise toEntity() => RoutineExercise(
        id: id,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        exerciseGifUrl: exerciseGifUrl,
        orderIndex: orderIndex,
        sets: sets.map((s) => s.toEntity()).toList(),
      );
}

/// Routine data model.
class RoutineModel {
  const RoutineModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.exercises = const [],
  });

  factory RoutineModel.fromJson(Map<String, dynamic> json) {
    final exercisesJson = json['routine_exercises'] as List<dynamic>? ?? [];
    return RoutineModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      name: json['name'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      exercises: exercisesJson
          .map((e) => RoutineExerciseModel.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex)),
    );
  }

  factory RoutineModel.fromEntity(Routine entity) {
    return RoutineModel(
      id: entity.id,
      userId: entity.userId,
      name: entity.name,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
      exercises: entity.exercises.map(RoutineExerciseModel.fromEntity).toList(),
    );
  }

  final String id;
  final String userId;
  final String name;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<RoutineExerciseModel> exercises;

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'name': name,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'routine_exercises': exercises.map((e) => e.toJson()).toList(),
      };

  Routine toEntity() => Routine(
        id: id,
        userId: userId,
        name: name,
        createdAt: createdAt,
        updatedAt: updatedAt,
        exercises: exercises.map((e) => e.toEntity()).toList(),
      );
}
