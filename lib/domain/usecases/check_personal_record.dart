import 'package:gym_log/core/utils/one_rep_max.dart';
import 'package:gym_log/domain/entities/workout_session.dart';

/// Rozhodne, zda dokončená série překonává osobní rekord.
///
/// Porovnává odhad 1RM — 100 kg × 10 je lepší výkon než 120 kg × 3,
/// i když je váha nižší. Pravidla odpovídají databázové funkci
/// `refresh_personal_records`.
class CheckPersonalRecord {
  const CheckPersonalRecord();

  bool call({
    required LoggedSet set,
    PersonalRecord? currentPr,
  }) {
    if (set.reps <= 0) return false;
    if (currentPr == null) return true;

    final setE1rm = estimatedOneRepMax(set.weight, set.reps);
    final prE1rm = currentPr.estimated1rm;

    if (setE1rm != null) return prE1rm == null || setE1rm > prE1rm;
    // Série bez váhy překoná jen rekord, který je taky bez váhy.
    if (prE1rm != null) return false;
    return set.reps > (currentPr.reps ?? 0);
  }
}
