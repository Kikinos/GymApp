import 'package:gym_log/domain/entities/routine.dart';

/// Routine repository interface.
abstract class RoutineRepository {
  Future<List<Routine>> getRoutines(String userId);
  Future<Routine?> getRoutineById(String id);
  Future<Routine> createRoutine(Routine routine);
  Future<Routine> updateRoutine(Routine routine);
  Future<void> deleteRoutine(String id);
  Future<void> syncPendingChanges(String userId);

  /// Před odhlášením: zkusí odeslat neuložené změny a pak smaže lokální
  /// kopie rutin i rozpracovaný trénink, aby na zařízení nezůstala data
  /// odhlášeného uživatele.
  /// Smaže lokální kopie rutin. S [keepPending] zůstanou neodeslané změny
  /// (odešlou se po dalším přihlášení), bez něj se smaže úplně vše.
  Future<void> clearLocalData(String userId, {bool keepPending = true});
}
