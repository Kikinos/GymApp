import 'dart:convert';

import 'package:gym_log/data/datasources/local/local_records.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lokální cache na webu, kde Isar nefunguje.
///
/// Katalog a rutiny jsou jen v paměti (zdrojem je server). Rozpracovaný
/// trénink se ukládá do `localStorage` (přes SharedPreferences), aby
/// přežil obnovení stránky nebo zavření záložky.
class IsarLocalDataSource {
  IsarLocalDataSource([Object? _]);

  static const cacheTtl = Duration(hours: 24);
  static const draftKey = 'active_workout_draft';

  final _exercises = <String, CachedExerciseRecord>{};
  final _lists = <String, CachedExerciseListRecord>{};
  final _routines = <String, LocalRoutineRecord>{};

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

  static const _draftSavedAtKey = '${draftKey}_saved_at';

  Future<void> saveDraft(String stateJson) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(draftKey, stateJson);
    await prefs.setString(
      _draftSavedAtKey,
      DateTime.now().toIso8601String(),
    );
  }

  Future<WorkoutDraftRecord?> getDraft() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(draftKey);
    if (json == null) return null;
    return WorkoutDraftRecord(
      draftKey: draftKey,
      stateJson: json,
      savedAt: DateTime.tryParse(prefs.getString(_draftSavedAtKey) ?? '') ??
          DateTime.now(),
    );
  }

  Future<void> clearDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(draftKey);
    await prefs.remove(_draftSavedAtKey);
  }

  /// Smaže data uživatele (rutiny a rozpracovaný trénink) — při odhlášení.
  ///
  /// S [keepPendingSync] zůstanou rutiny, které se ještě nepodařilo
  /// odeslat na server.
  Future<void> clearUserData({bool keepPendingSync = false}) async {
    _routines.removeWhere((_, r) => !keepPendingSync || !r.pendingSync);
    await clearDraft();
  }

  static String encodeJson(Object data) => jsonEncode(data);
  static dynamic decodeJson(String data) => jsonDecode(data);
}
