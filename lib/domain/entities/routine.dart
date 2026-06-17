/// Planned set within a routine exercise template.
class RoutineSetPlan {
  const RoutineSetPlan({
    required this.id,
    this.reps,
    this.weight,
  });

  final String id;
  final int? reps;
  final double? weight;

  RoutineSetPlan copyWith({
    String? id,
    int? reps,
    double? weight,
    bool clearReps = false,
    bool clearWeight = false,
  }) {
    return RoutineSetPlan(
      id: id ?? this.id,
      reps: clearReps ? null : (reps ?? this.reps),
      weight: clearWeight ? null : (weight ?? this.weight),
    );
  }
}

/// Exercise entry within a routine template.
class RoutineExercise {
  const RoutineExercise({
    required this.id,
    required this.exerciseId,
    required this.exerciseName,
    this.exerciseGifUrl,
    required this.orderIndex,
    List<RoutineSetPlan>? sets,
  }) : sets = sets ?? const [RoutineSetPlan(id: 'default')];

  final String id;
  final String exerciseId;
  final String exerciseName;
  final String? exerciseGifUrl;
  final int orderIndex;
  final List<RoutineSetPlan> sets;

  RoutineExercise copyWith({
    String? id,
    String? exerciseId,
    String? exerciseName,
    String? exerciseGifUrl,
    int? orderIndex,
    List<RoutineSetPlan>? sets,
  }) {
    return RoutineExercise(
      id: id ?? this.id,
      exerciseId: exerciseId ?? this.exerciseId,
      exerciseName: exerciseName ?? this.exerciseName,
      exerciseGifUrl: exerciseGifUrl ?? this.exerciseGifUrl,
      orderIndex: orderIndex ?? this.orderIndex,
      sets: sets ?? this.sets,
    );
  }
}

/// Workout routine template.
class Routine {
  const Routine({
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
  final List<RoutineExercise> exercises;

  Routine copyWith({
    String? id,
    String? userId,
    String? name,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
    List<RoutineExercise>? exercises,
  }) {
    return Routine(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      exercises: exercises ?? this.exercises,
    );
  }
}
