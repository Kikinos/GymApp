import '../entities/routine.dart';

/// Routine repository interface.
abstract class RoutineRepository {
  Future<List<Routine>> getRoutines(String userId);
  Future<Routine?> getRoutineById(String id);
  Future<Routine> createRoutine(Routine routine);
  Future<Routine> updateRoutine(Routine routine);
  Future<void> deleteRoutine(String id);
  Future<void> syncPendingChanges(String userId);
}
