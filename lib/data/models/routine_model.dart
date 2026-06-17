import '../../domain/entities/routine.dart';

/// Routine set plan data model.
class RoutineSetPlanModel {
  const RoutineSetPlanModel({
    required this.id,
    this.reps,
    this.weight,
  });

  final String id;
  final int? reps;
  final double? weight;

  factory RoutineSetPlanModel.fromJson(Map<String, dynamic> json) {
    return RoutineSetPlanModel(
      id: json['id'] as String,
      reps: json['reps'] as int?,
      weight: (json['weight'] as num?)?.toDouble(),
    );
  }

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

  factory RoutineSetPlanModel.fromEntity(RoutineSetPlan entity) {
    return RoutineSetPlanModel(
      id: entity.id,
      reps: entity.reps,
      weight: entity.weight,
    );
  }
}

/// Routine exercise data model.
class RoutineExerciseModel {
  const RoutineExerciseModel({
    required this.id,
    required this.exerciseId,
    required this.exerciseName,
    this.exerciseGifUrl,
    required this.orderIndex,
    this.sets = const [],
  });

  final String id;
  final String exerciseId;
  final String exerciseName;
  final String? exerciseGifUrl;
  final int orderIndex;
  final List<RoutineSetPlanModel> sets;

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

  static List<RoutineSetPlanModel> _parseSets(Map<String, dynamic> json) {
    final setsJson = json['sets'] as List<dynamic>?;
    if (setsJson != null) {
      if (setsJson.isEmpty) {
        return [RoutineSetPlanModel(id: '${json['id']}_set_0')];
      }
      return setsJson
          .map((s) => RoutineSetPlanModel.fromJson(s as Map<String, dynamic>))
          .toList();
    }

    final count = (json['default_sets'] as int?) ?? 1;
    final reps = json['default_reps'] as int?;
    final weight = (json['default_weight'] as num?)?.toDouble();
    final exerciseId = json['id'] as String;

    if (count <= 1 && reps == null && weight == null) {
      return [RoutineSetPlanModel(id: '${exerciseId}_set_0')];
    }

    return List.generate(
      count,
      (i) => RoutineSetPlanModel(
        id: '${exerciseId}_set_$i',
        reps: reps,
        weight: weight,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'exercise_id': exerciseId,
        'exercise_name': exerciseName,
        'exercise_gif_url': exerciseGifUrl,
        'order_index': orderIndex,
        'sets': sets.map((s) => s.toJson()).toList(),
        'default_sets': sets.isEmpty ? 1 : sets.length,
      };

  RoutineExercise toEntity() => RoutineExercise(
        id: id,
        exerciseId: exerciseId,
        exerciseName: exerciseName,
        exerciseGifUrl: exerciseGifUrl,
        orderIndex: orderIndex,
        sets: sets.map((s) => s.toEntity()).toList(),
      );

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
}

/// Routine data model.
class RoutineModel {
  const RoutineModel({
    required this.id,
    required this.userId,
    required this.name,
    this.description,
    required this.createdAt,
    required this.updatedAt,
    this.exercises = const [],
  });

  final String id;
  final String userId;
  final String name;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;
  final List<RoutineExerciseModel> exercises;

  factory RoutineModel.fromJson(Map<String, dynamic> json) {
    final exercisesJson = json['routine_exercises'] as List<dynamic>? ?? [];
    return RoutineModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      exercises: exercisesJson
          .map((e) => RoutineExerciseModel.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex)),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'name': name,
        'description': description,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
        'routine_exercises': exercises.map((e) => e.toJson()).toList(),
      };

  Routine toEntity() => Routine(
        id: id,
        userId: userId,
        name: name,
        description: description,
        createdAt: createdAt,
        updatedAt: updatedAt,
        exercises: exercises.map((e) => e.toEntity()).toList(),
      );

  factory RoutineModel.fromEntity(Routine entity) {
    return RoutineModel(
      id: entity.id,
      userId: entity.userId,
      name: entity.name,
      description: entity.description,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
      exercises: entity.exercises
          .map(RoutineExerciseModel.fromEntity)
          .toList(),
    );
  }
}
