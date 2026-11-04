import '../entities/active_workout.dart';
import '../entities/workout_session.dart';
import '../repositories/workout_repository.dart';

/// Finishes a workout session and persists all logged sets.
class FinishWorkout {
  const FinishWorkout(this._repository);

  final WorkoutRepository _repository;

  Future<WorkoutSession> call({
    required ActiveWorkoutState state,
    required String userId,
    String? notes,
  }) async {
    final finishedAt = DateTime.now();
    final session = WorkoutSession(
      id: state.sessionId,
      userId: userId,
      routineId: state.routineId,
      routineName: state.routineName,
      startedAt: state.startedAt,
      finishedAt: finishedAt,
      durationSeconds: state.elapsedSeconds,
      notes: (notes == null || notes.isEmpty) ? null : notes,
    );

    final sets = state.toLoggedSets(finishedAt: finishedAt);
    final result = await _repository.finishWorkout(
      session: session,
      sets: sets,
    );
    await _repository.clearDraft();
    return result;
  }
}
