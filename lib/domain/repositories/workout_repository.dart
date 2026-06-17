import '../entities/active_workout.dart';
import '../entities/workout_session.dart';

/// Workout session repository interface.
abstract class WorkoutRepository {
  Future<WorkoutSession> startWorkout({
    required String userId,
    required String routineId,
    required String routineName,
    required List<ActiveExercise> exercises,
  });

  Future<WorkoutSession> finishWorkout({
    required WorkoutSession session,
    required List<LoggedSet> sets,
  });

  Future<List<WorkoutSession>> getWorkoutHistory(String userId, {int? limit});
  Future<WorkoutSession?> getSessionById(String id);
  Future<List<LoggedSet>> getLoggedSets(String sessionId);
  Future<WorkoutSession?> getLastWorkout(String userId);
  Future<List<WorkoutSession>> getWorkoutsThisWeek(String userId);

  Future<void> saveDraft(ActiveWorkoutDraft draft);
  Future<ActiveWorkoutDraft?> getDraft();
  Future<void> clearDraft();

  Future<List<PersonalRecord>> getPersonalRecords(String userId, {int? limit});
  Future<PersonalRecord?> getPersonalRecord(String userId, String exerciseId);
}
