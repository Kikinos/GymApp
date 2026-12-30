import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/repositories/workout_repository.dart';

/// Saves active workout draft to local storage.
class SaveWorkoutDraft {
  const SaveWorkoutDraft(this._repository);

  final WorkoutRepository _repository;

  Future<void> call(ActiveWorkoutState state) {
    return _repository.saveDraft(
      ActiveWorkoutDraft(state: state, savedAt: DateTime.now()),
    );
  }
}

/// Restores active workout draft from local storage.
class RestoreWorkoutDraft {
  const RestoreWorkoutDraft(this._repository);

  final WorkoutRepository _repository;

  Future<ActiveWorkoutDraft?> call() => _repository.getDraft();
}
