/// Platform-agnostic local cache records (no Isar types).
class CachedExerciseRecord {
  CachedExerciseRecord({
    required this.exerciseId,
    required this.name,
    required this.gifUrl,
    required this.bodyParts,
    required this.equipments,
    required this.targetMuscles,
    required this.secondaryMuscles,
    required this.instructions,
    required this.cachedAt,
  });

  final String exerciseId;
  final String name;
  final String gifUrl;
  final List<String> bodyParts;
  final List<String> equipments;
  final List<String> targetMuscles;
  final List<String> secondaryMuscles;
  final List<String> instructions;
  final DateTime cachedAt;
}

class CachedExerciseListRecord {
  CachedExerciseListRecord({
    required this.cacheKey,
    required this.jsonData,
    required this.cachedAt,
  });

  final String cacheKey;
  final String jsonData;
  final DateTime cachedAt;
}

class LocalRoutineRecord {
  LocalRoutineRecord({
    required this.routineId,
    required this.userId,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    required this.exercisesJson,
    this.description,
    this.pendingSync = false,
    this.isDeleted = false,
  });

  final String routineId;
  final String userId;
  final String name;
  final String? description;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String exercisesJson;
  bool pendingSync;
  bool isDeleted;
}

class WorkoutDraftRecord {
  WorkoutDraftRecord({
    required this.draftKey,
    required this.stateJson,
    required this.savedAt,
  });

  final String draftKey;
  final String stateJson;
  final DateTime savedAt;
}
