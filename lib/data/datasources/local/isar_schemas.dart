import 'package:isar/isar.dart';

part 'isar_schemas.g.dart';

/// Cached single exercise from ExerciseDB.
@collection
class CachedExerciseEntity {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String exerciseId;

  late String name;
  late String gifUrl;
  late List<String> bodyParts;
  late List<String> equipments;
  late List<String> targetMuscles;
  late List<String> secondaryMuscles;
  late List<String> instructions;
  late DateTime cachedAt;
}

/// Cached exercise list query result.
@collection
class CachedExerciseListEntity {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String cacheKey;

  late String jsonData;
  late DateTime cachedAt;
}

/// Local routine with sync status.
@collection
class LocalRoutineEntity {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String routineId;

  late String userId;
  late String name;
  String? description;
  late DateTime createdAt;
  late DateTime updatedAt;
  late String exercisesJson;
  @Index()
  late bool pendingSync;
  late bool isDeleted;
}

/// Active workout draft for crash recovery.
@collection
class WorkoutDraftEntity {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String draftKey;

  late String stateJson;
  late DateTime savedAt;
}
