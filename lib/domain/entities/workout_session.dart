import 'package:gym_log/core/utils/one_rep_max.dart';

/// Completed or in-progress workout session.
class WorkoutSession {
  const WorkoutSession({
    required this.id,
    required this.userId,
    required this.routineName,
    required this.startedAt,
    this.routineId,
    this.finishedAt,
    this.durationSeconds,
    this.notes,
    this.setCount = 0,
  });

  final String id;
  final String userId;
  final String? routineId;
  final String routineName;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final int? durationSeconds;
  final String? notes;
  final int setCount;

  WorkoutSession copyWith({
    String? id,
    String? userId,
    String? routineId,
    String? routineName,
    DateTime? startedAt,
    DateTime? finishedAt,
    int? durationSeconds,
    String? notes,
    int? setCount,
  }) {
    return WorkoutSession(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      routineId: routineId ?? this.routineId,
      routineName: routineName ?? this.routineName,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      notes: notes ?? this.notes,
      setCount: setCount ?? this.setCount,
    );
  }
}

/// Cvik v uloženém tréninku (tabulka `workout_exercises`) i se sériemi.
///
/// Při ukládání [id] a [position] doplní databáze — pořadí cviků
/// i sérií určuje pozice v seznamu.
class WorkoutExercise {
  const WorkoutExercise({
    required this.exerciseId,
    required this.exerciseName,
    this.id = '',
    this.position = 0,
    this.sets = const [],
  });

  final String id;

  /// Pořadí cviku v tréninku od 0.
  final int position;
  final String exerciseId;

  /// Snímek názvu cviku v době tréninku.
  final String exerciseName;
  final List<LoggedSet> sets;

  /// Nejvyšší odhad 1RM ze sérií; null u cviků bez váhy.
  double? get bestEstimated1rm {
    double? best;
    for (final set in sets) {
      final e1rm = estimatedOneRepMax(set.weight, set.reps);
      if (e1rm != null && (best == null || e1rm > best)) best = e1rm;
    }
    return best;
  }
}

/// Objem tréninku v kg: součet váha × opakování přes všechny série.
/// Série bez váhy (vlastní váha těla) se nezapočítávají — stejně jako
/// v databázové funkci `get_profile_stats`.
double workoutVolumeKg(Iterable<WorkoutExercise> exercises) {
  var total = 0.0;
  for (final exercise in exercises) {
    for (final set in exercise.sets) {
      final weight = set.weight;
      if (weight != null) total += weight * set.reps;
    }
  }
  return total;
}

/// Odcvičená série cviku (tabulka `logged_sets`).
class LoggedSet {
  const LoggedSet({
    required this.setNumber,
    required this.reps,
    this.id = '',
    this.weight,
    this.loggedAt,
  });

  final String id;

  /// Pořadí série v rámci cviku od 1.
  final int setNumber;
  final int reps;

  /// Váha v kg; null = cvik s vlastní vahou.
  final double? weight;

  /// Kdy uživatel sérii odškrtl.
  final DateTime? loggedAt;
}

/// Jeden trénink v historii cviku: kdy a v jaké rutině se cvik cvičil.
class ExerciseHistoryEntry {
  const ExerciseHistoryEntry({
    required this.sessionId,
    required this.routineName,
    required this.startedAt,
    required this.exercise,
  });

  final String sessionId;
  final String routineName;
  final DateTime startedAt;
  final WorkoutExercise exercise;
}

/// Osobní rekord cviku: série s nejvyšším odhadem 1RM.
///
/// [weight] a [reps] jsou váha a opakování téže (rekordní) série, ne dvě
/// nezávislá maxima. U cviků bez váhy je [estimated1rm] null a rekordem
/// je série s nejvíce opakováními.
class PersonalRecord {
  const PersonalRecord({
    required this.id,
    required this.userId,
    required this.exerciseId,
    required this.exerciseName,
    required this.achievedAt,
    this.weight,
    this.reps,
    this.estimated1rm,
    this.sessionId,
  });

  final String id;
  final String userId;
  final String exerciseId;
  final String exerciseName;

  /// Váha rekordní série v kg; null u cviků bez váhy.
  final double? weight;

  /// Opakování rekordní série.
  final int? reps;
  final double? estimated1rm;

  /// Trénink, ve kterém rekord padl.
  final String? sessionId;
  final DateTime achievedAt;
}
