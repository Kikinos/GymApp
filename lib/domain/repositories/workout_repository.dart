import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/workout_session.dart';

/// Workout session repository interface.
abstract class WorkoutRepository {
  Future<WorkoutSession> startWorkout({
    required String userId,
    required String routineId,
    required String routineName,
    required List<ActiveExercise> exercises,
  });

  /// Uloží dokončený trénink s cviky a jejich odcvičenými sériemi.
  Future<WorkoutSession> finishWorkout({
    required WorkoutSession session,
    required List<WorkoutExercise> exercises,
  });

  /// Dokončené tréninky od nejnovějšího; s [limit] jen stránka od [offset],
  /// s [from] a [to] jen tréninky začaté v intervalu [from, to).
  Future<List<WorkoutSession>> getWorkoutHistory(
    String userId, {
    int? limit,
    int offset = 0,
    DateTime? from,
    DateTime? to,
  });
  Future<WorkoutSession?> getSessionById(String id);

  /// Cviky uloženého tréninku i se sériemi, v pořadí cvičení.
  Future<List<WorkoutExercise>> getWorkoutExercises(String sessionId);

  /// Tréninky, ve kterých uživatel cvičil [exerciseId], od nejnovějšího;
  /// s [from] a [to] jen tréninky začaté v intervalu [from, to).
  Future<List<ExerciseHistoryEntry>> getExerciseHistory(
    String exerciseId, {
    int limit = 20,
    int offset = 0,
    DateTime? from,
    DateTime? to,
  });
  Future<WorkoutSession?> getLastWorkout(String userId);
  Future<List<WorkoutSession>> getWorkoutsThisWeek(String userId);

  Future<void> saveDraft(ActiveWorkoutDraft draft);
  Future<ActiveWorkoutDraft?> getDraft();
  Future<void> clearDraft();

  Future<List<PersonalRecord>> getPersonalRecords(String userId, {int? limit});
  Future<PersonalRecord?> getPersonalRecord(String userId, String exerciseId);
}
