import '../entities/active_workout.dart';
import '../entities/workout_session.dart';
import '../repositories/workout_repository.dart';

/// Checks if a completed set beats the current personal record.
class CheckPersonalRecord {
  const CheckPersonalRecord();

  bool call({
    required LoggedSet set,
    PersonalRecord? currentPr,
  }) {
    if (currentPr == null) return set.weight != null || set.reps > 0;

    final setWeight = set.weight ?? 0;
    final prWeight = currentPr.maxWeight ?? 0;

    if (setWeight > prWeight) return true;
    if (setWeight == prWeight && set.reps > (currentPr.maxReps ?? 0)) {
      return true;
    }
    return false;
  }
}
