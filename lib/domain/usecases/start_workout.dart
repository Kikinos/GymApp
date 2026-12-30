import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/domain/repositories/workout_repository.dart';

/// Starts a new workout session from a routine.
class StartWorkout {
  const StartWorkout(this._repository);

  final WorkoutRepository _repository;

  Future<ActiveWorkoutState> call({
    required String userId,
    required Routine routine,
  }) async {
    final exercises =
        routine.exercises.map((e) => e.toActiveExercise()).toList();

    final session = await _repository.startWorkout(
      userId: userId,
      routineId: routine.id,
      routineName: routine.name,
      exercises: exercises,
    );

    return ActiveWorkoutState(
      sessionId: session.id,
      routineId: routine.id,
      routineName: routine.name,
      startedAt: session.startedAt,
      exercises: exercises,
    );
  }
}
