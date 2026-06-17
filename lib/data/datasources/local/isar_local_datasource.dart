import 'dart:convert';

import 'package:isar/isar.dart';

import 'isar_schemas.dart';

/// Local cache operations for exercises and routines.
class IsarLocalDataSource {
  IsarLocalDataSource(this._isar);

  final Isar _isar;
  static const cacheTtl = Duration(hours: 24);
  static const draftKey = 'active_workout_draft';

  Future<bool> isCacheValid(DateTime cachedAt) =>
      Future.value(DateTime.now().difference(cachedAt) < cacheTtl);

  // Exercise cache
  Future<void> cacheExercise(CachedExerciseEntity entity) async {
    await _isar.writeTxn(() async {
      await _isar.cachedExerciseEntitys.put(entity);
    });
  }

  Future<CachedExerciseEntity?> getCachedExercise(String exerciseId) async {
    return _isar.cachedExerciseEntitys
        .where()
        .exerciseIdEqualTo(exerciseId)
        .findFirst();
  }

  Future<void> cacheExerciseList(String key, String jsonData) async {
    await _isar.writeTxn(() async {
      await _isar.cachedExerciseListEntitys.put(
        CachedExerciseListEntity()
          ..cacheKey = key
          ..jsonData = jsonData
          ..cachedAt = DateTime.now(),
      );
    });
  }

  Future<CachedExerciseListEntity?> getCachedExerciseList(String key) async {
    return _isar.cachedExerciseListEntitys
        .where()
        .cacheKeyEqualTo(key)
        .findFirst();
  }

  // Routine cache
  Future<void> saveLocalRoutine(LocalRoutineEntity entity) async {
    await _isar.writeTxn(() async {
      await _isar.localRoutineEntitys.put(entity);
    });
  }

  Future<List<LocalRoutineEntity>> getLocalRoutines(String userId) async {
    return _isar.localRoutineEntitys
        .filter()
        .userIdEqualTo(userId)
        .and()
        .isDeletedEqualTo(false)
        .sortByUpdatedAtDesc()
        .findAll();
  }

  Future<LocalRoutineEntity?> getLocalRoutine(String routineId) async {
    return _isar.localRoutineEntitys
        .where()
        .routineIdEqualTo(routineId)
        .findFirst();
  }

  Future<List<LocalRoutineEntity>> getPendingSyncRoutines() async {
    return _isar.localRoutineEntitys
        .filter()
        .pendingSyncEqualTo(true)
        .findAll();
  }

  Future<void> markRoutineSynced(String routineId) async {
    final entity = await getLocalRoutine(routineId);
    if (entity == null) return;
    entity.pendingSync = false;
    await _isar.writeTxn(() async {
      await _isar.localRoutineEntitys.put(entity);
    });
  }

  // Workout draft
  Future<void> saveDraft(String stateJson) async {
    await _isar.writeTxn(() async {
      await _isar.workoutDraftEntitys.put(
        WorkoutDraftEntity()
          ..draftKey = draftKey
          ..stateJson = stateJson
          ..savedAt = DateTime.now(),
      );
    });
  }

  Future<WorkoutDraftEntity?> getDraft() async {
    return _isar.workoutDraftEntitys
        .where()
        .draftKeyEqualTo(draftKey)
        .findFirst();
  }

  Future<void> clearDraft() async {
    await _isar.writeTxn(() async {
      final draft = await getDraft();
      if (draft != null) {
        await _isar.workoutDraftEntitys.delete(draft.id);
      }
    });
  }

  /// Helper to encode list to JSON string.
  static String encodeJson(Object data) => jsonEncode(data);
  static dynamic decodeJson(String data) => jsonDecode(data);
}
