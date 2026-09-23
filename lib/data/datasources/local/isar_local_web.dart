import 'dart:convert';

import 'local_records.dart';

/// In-memory local cache used on web (Isar is not available).
class IsarLocalDataSource {
  IsarLocalDataSource([Object? _]);

  static const cacheTtl = Duration(hours: 24);
  static const draftKey = 'active_workout_draft';

  final _exercises = <String, CachedExerciseRecord>{};
  final _lists = <String, CachedExerciseListRecord>{};
  final _routines = <String, LocalRoutineRecord>{};
  WorkoutDraftRecord? _draft;

  Future<bool> isCacheValid(DateTime cachedAt) =>
      Future.value(DateTime.now().difference(cachedAt) < cacheTtl);

  Future<void> cacheExercise(CachedExerciseRecord entity) async {
    _exercises[entity.exerciseId] = entity;
  }

  Future<CachedExerciseRecord?> getCachedExercise(String exerciseId) async {
    return _exercises[exerciseId];
  }

  Future<void> cacheExerciseList(String key, String jsonData) async {
    _lists[key] = CachedExerciseListRecord(
      cacheKey: key,
      jsonData: jsonData,
      cachedAt: DateTime.now(),
    );
  }

  Future<CachedExerciseListRecord?> getCachedExerciseList(String key) async {
    return _lists[key];
  }

  Future<void> saveLocalRoutine(LocalRoutineRecord entity) async {
    _routines[entity.routineId] = entity;
  }

  Future<List<LocalRoutineRecord>> getLocalRoutines(String userId) async {
    final list = _routines.values
        .where((r) => r.userId == userId && !r.isDeleted)
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<LocalRoutineRecord?> getLocalRoutine(String routineId) async {
    return _routines[routineId];
  }

  Future<List<LocalRoutineRecord>> getPendingSyncRoutines() async {
    return _routines.values.where((r) => r.pendingSync).toList();
  }

  Future<void> markRoutineSynced(String routineId) async {
    final entity = _routines[routineId];
    if (entity == null) return;
    entity.pendingSync = false;
  }

  Future<void> saveDraft(String stateJson) async {
    _draft = WorkoutDraftRecord(
      draftKey: draftKey,
      stateJson: stateJson,
      savedAt: DateTime.now(),
    );
  }

  Future<WorkoutDraftRecord?> getDraft() async => _draft;

  Future<void> clearDraft() async {
    _draft = null;
  }

  static String encodeJson(Object data) => jsonEncode(data);
  static dynamic decodeJson(String data) => jsonDecode(data);
}
