import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/domain/repositories/workout_repository.dart';

/// Finishes a workout session and persists all logged sets.
class FinishWorkout {
  const FinishWorkout(this._repository);

  final WorkoutRepository _repository;

  /// [durationSeconds] je ručně upravená délka (uživatel zapomněl trénink
  /// ukončit, nebo ho ukládá později, protože neměl signál). Konec tréninku
  /// se pak posune na začátek + délku, ale nejpozději na teď.
  Future<WorkoutSession> call({
    required ActiveWorkoutState state,
    required String userId,
    String? notes,
    int? durationSeconds,
  }) async {
    // Do historie patří jen tréninky, ve kterých se opravdu cvičilo.
    // Prázdný trénink se má zahodit (ActiveWorkoutNotifier.discard).
    if (state.completedSetCount == 0) {
      throw StateError('Trénink bez odcvičené série se neukládá.');
    }

    final now = DateTime.now();
    var finishedAt = now;
    var duration = state.elapsedSeconds;
    if (durationSeconds != null) {
      duration = durationSeconds < 0 ? 0 : durationSeconds;
      final edited = state.startedAt.add(Duration(seconds: duration));
      if (edited.isBefore(now)) finishedAt = edited;
    }
    final session = WorkoutSession(
      id: state.sessionId,
      userId: userId,
      routineId: state.routineId,
      routineName: state.routineName,
      startedAt: state.startedAt,
      finishedAt: finishedAt,
      durationSeconds: duration,
      notes: (notes == null || notes.isEmpty) ? null : notes,
    );

    final result = await _repository.finishWorkout(
      session: session,
      exercises: state.toWorkoutExercises(finishedAt: finishedAt),
    );
    await _repository.clearDraft();
    return result;
  }
}
