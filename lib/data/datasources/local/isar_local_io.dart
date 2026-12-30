import 'dart:convert';

import 'package:gym_log/data/datasources/local/isar_schemas.dart';
import 'package:gym_log/data/datasources/local/isar_service.dart';
import 'package:gym_log/data/datasources/local/local_records.dart';
import 'package:isar/isar.dart';

/// Local cache backed by Isar, with an in-memory fallback.
class IsarLocalDataSource {
  IsarLocalDataSource([Object? _]) : _isar = IsarService.instanceOrNull;

  final Isar? _isar;
  static const cacheTtl = Duration(hours: 24);
  static const draftKey = 'active_workout_draft';

  final _exercises = <String, CachedExerciseRecord>{};
  final _lists = <String, CachedExerciseListRecord>{};
  final _routines = <String, LocalRoutineRecord>{};
  WorkoutDraftRecord? _draft;

  Future<bool> isCacheValid(DateTime cachedAt) =>
      Future.value(DateTime.now().difference(cachedAt) < cacheTtl);

  Future<void> cacheExercise(CachedExerciseRecord entity) async {
    final isar = _isar;
    if (isar == null) {
      _exercises[entity.exerciseId] = entity;
      return;
    }
    await isar.writeTxn(() async {
      await isar.cachedExerciseEntitys.put(_exerciseToEntity(entity));
    });
  }

  Future<CachedExerciseRecord?> getCachedExercise(String exerciseId) async {
    final isar = _isar;
    if (isar == null) return _exercises[exerciseId];
    final found = await isar.cachedExerciseEntitys
        .where()
        .exerciseIdEqualTo(exerciseId)
        .findFirst();
    return found == null ? null : _exerciseToRecord(found);
  }

  Future<void> cacheExerciseList(String key, String jsonData) async {
    final isar = _isar;
    if (isar == null) {
      _lists[key] = CachedExerciseListRecord(
        cacheKey: key,
        jsonData: jsonData,
        cachedAt: DateTime.now(),
      );
      return;
    }
    await isar.writeTxn(() async {
      await isar.cachedExerciseListEntitys.put(
        CachedExerciseListEntity()
          ..cacheKey = key
          ..jsonData = jsonData
          ..cachedAt = DateTime.now(),
      );
    });
  }

  Future<CachedExerciseListRecord?> getCachedExerciseList(String key) async {
    final isar = _isar;
    if (isar == null) return _lists[key];
    final found = await isar.cachedExerciseListEntitys
        .where()
        .cacheKeyEqualTo(key)
        .findFirst();
    return found == null
        ? null
        : CachedExerciseListRecord(
            cacheKey: found.cacheKey,
            jsonData: found.jsonData,
            cachedAt: found.cachedAt,
          );
  }

  Future<void> saveLocalRoutine(LocalRoutineRecord entity) async {
    final isar = _isar;
    if (isar == null) {
      _routines[entity.routineId] = entity;
      return;
    }
    await isar.writeTxn(() async {
      await isar.localRoutineEntitys.put(_routineToEntity(entity));
    });
  }

  Future<List<LocalRoutineRecord>> getLocalRoutines(String userId) async {
    final isar = _isar;
    if (isar == null) {
      final list = _routines.values
          .where((r) => r.userId == userId && !r.isDeleted)
          .toList()
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      return list;
    }
    final found = await isar.localRoutineEntitys
        .filter()
        .userIdEqualTo(userId)
        .and()
        .isDeletedEqualTo(false)
        .sortByUpdatedAtDesc()
        .findAll();
    return found.map(_routineToRecord).toList();
  }

  Future<LocalRoutineRecord?> getLocalRoutine(String routineId) async {
    final isar = _isar;
    if (isar == null) return _routines[routineId];
    final found = await isar.localRoutineEntitys
        .where()
        .routineIdEqualTo(routineId)
        .findFirst();
    return found == null ? null : _routineToRecord(found);
  }

  Future<List<LocalRoutineRecord>> getPendingSyncRoutines() async {
    final isar = _isar;
    if (isar == null) {
      return _routines.values.where((r) => r.pendingSync).toList();
    }
    final found = await isar.localRoutineEntitys
        .filter()
        .pendingSyncEqualTo(true)
        .findAll();
    return found.map(_routineToRecord).toList();
  }

  Future<void> markRoutineSynced(String routineId) async {
    final entity = await getLocalRoutine(routineId);
    if (entity == null) return;
    entity.pendingSync = false;
    await saveLocalRoutine(entity);
  }

  Future<void> saveDraft(String stateJson) async {
    final isar = _isar;
    if (isar == null) {
      _draft = WorkoutDraftRecord(
        draftKey: draftKey,
        stateJson: stateJson,
        savedAt: DateTime.now(),
      );
      return;
    }
    await isar.writeTxn(() async {
      await isar.workoutDraftEntitys.put(
        WorkoutDraftEntity()
          ..draftKey = draftKey
          ..stateJson = stateJson
          ..savedAt = DateTime.now(),
      );
    });
  }

  Future<WorkoutDraftRecord?> getDraft() async {
    final isar = _isar;
    if (isar == null) return _draft;
    final found = await isar.workoutDraftEntitys
        .where()
        .draftKeyEqualTo(draftKey)
        .findFirst();
    return found == null
        ? null
        : WorkoutDraftRecord(
            draftKey: found.draftKey,
            stateJson: found.stateJson,
            savedAt: found.savedAt,
          );
  }

  Future<void> clearDraft() async {
    final isar = _isar;
    if (isar == null) {
      _draft = null;
      return;
    }
    await isar.writeTxn(() async {
      final draft = await isar.workoutDraftEntitys
          .where()
          .draftKeyEqualTo(draftKey)
          .findFirst();
      if (draft != null) {
        await isar.workoutDraftEntitys.delete(draft.id);
      }
    });
  }

  /// Smaže data uživatele (rutiny a rozpracovaný trénink) — při odhlášení.
  ///
  /// Cache katalogu cviků zůstává: není osobní a stahovat ji znovu je
  /// pomalé. S [keepPendingSync] zůstanou rutiny, které se ještě
  /// nepodařilo odeslat na server.
  Future<void> clearUserData({bool keepPendingSync = false}) async {
    _routines.removeWhere((_, r) => !keepPendingSync || !r.pendingSync);
    _draft = null;
    final isar = _isar;
    if (isar == null) return;
    await isar.writeTxn(() async {
      if (keepPendingSync) {
        await isar.localRoutineEntitys
            .filter()
            .pendingSyncEqualTo(false)
            .deleteAll();
      } else {
        await isar.localRoutineEntitys.clear();
      }
      await isar.workoutDraftEntitys.clear();
    });
  }

  static String encodeJson(Object data) => jsonEncode(data);
  static dynamic decodeJson(String data) => jsonDecode(data);

  CachedExerciseEntity _exerciseToEntity(CachedExerciseRecord entity) {
    return CachedExerciseEntity()
      ..exerciseId = entity.exerciseId
      ..name = entity.name
      ..gifUrl = entity.gifUrl
      ..bodyParts = entity.bodyParts
      ..equipments = entity.equipments
      ..targetMuscles = entity.targetMuscles
      ..secondaryMuscles = entity.secondaryMuscles
      ..instructions = entity.instructions
      ..cachedAt = entity.cachedAt;
  }

  CachedExerciseRecord _exerciseToRecord(CachedExerciseEntity entity) {
    return CachedExerciseRecord(
      exerciseId: entity.exerciseId,
      name: entity.name,
      gifUrl: entity.gifUrl,
      bodyParts: entity.bodyParts,
      equipments: entity.equipments,
      targetMuscles: entity.targetMuscles,
      secondaryMuscles: entity.secondaryMuscles,
      instructions: entity.instructions,
      cachedAt: entity.cachedAt,
    );
  }

  LocalRoutineEntity _routineToEntity(LocalRoutineRecord entity) {
    return LocalRoutineEntity()
      ..routineId = entity.routineId
      ..userId = entity.userId
      ..name = entity.name
      ..createdAt = entity.createdAt
      ..updatedAt = entity.updatedAt
      ..exercisesJson = entity.exercisesJson
      ..pendingSync = entity.pendingSync
      ..isDeleted = entity.isDeleted;
  }

  LocalRoutineRecord _routineToRecord(LocalRoutineEntity entity) {
    return LocalRoutineRecord(
      routineId: entity.routineId,
      userId: entity.userId,
      name: entity.name,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
      exercisesJson: entity.exercisesJson,
      pendingSync: entity.pendingSync,
      isDeleted: entity.isDeleted,
    );
  }
}
