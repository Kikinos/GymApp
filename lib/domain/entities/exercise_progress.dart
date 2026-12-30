import 'package:gym_log/core/utils/one_rep_max.dart';
import 'package:gym_log/domain/entities/workout_session.dart';

/// Co graf progrese cviku ukazuje.
enum ProgressMetric {
  /// Nejvyšší odhad 1RM v tréninku (Epley) — srovnatelný napříč různými
  /// počty opakování.
  oneRepMax,

  /// Nejtěžší odcvičená série v tréninku.
  maxWeight,

  /// Objem cviku v tréninku: součet váha × opakování.
  volume,

  /// Nejvíc opakování v jedné sérii — pro cviky s vlastní vahou.
  maxReps,
}

/// Jeden bod grafu: trénink a hodnota zvolené metriky.
class ProgressPoint {
  const ProgressPoint({required this.date, required this.value});

  final DateTime date;

  /// Hodnota v kg (u [ProgressMetric.maxReps] počet opakování).
  final double value;
}

/// Převede historii cviku na body grafu, od nejstaršího tréninku.
///
/// Tréninky, ve kterých metrika nemá hodnotu (např. 1RM u sérií bez
/// váhy), se vynechají.
List<ProgressPoint> exerciseProgress(
  Iterable<ExerciseHistoryEntry> history,
  ProgressMetric metric,
) {
  final points = <ProgressPoint>[];
  for (final entry in history) {
    final value = _metricValue(entry.exercise.sets, metric);
    if (value == null) continue;
    points.add(ProgressPoint(date: entry.startedAt, value: value));
  }
  points.sort((a, b) => a.date.compareTo(b.date));
  return points;
}

/// Má cvik v historii aspoň jednu sérii s váhou? Bez ní dává smysl jen
/// graf opakování.
bool historyHasWeights(Iterable<ExerciseHistoryEntry> history) => history.any(
      (e) => e.exercise.sets.any((s) => (s.weight ?? 0) > 0),
    );

double? _metricValue(List<LoggedSet> sets, ProgressMetric metric) {
  double? best;
  void consider(double? v) {
    if (v != null && (best == null || v > best!)) best = v;
  }

  switch (metric) {
    case ProgressMetric.oneRepMax:
      for (final s in sets) {
        consider(estimatedOneRepMax(s.weight, s.reps));
      }
      return best;
    case ProgressMetric.maxWeight:
      for (final s in sets) {
        final w = s.weight;
        if (w != null && w > 0) consider(w);
      }
      return best;
    case ProgressMetric.volume:
      var total = 0.0;
      for (final s in sets) {
        final w = s.weight;
        if (w != null && w > 0) total += w * s.reps;
      }
      return total > 0 ? total : null;
    case ProgressMetric.maxReps:
      for (final s in sets) {
        if (s.reps > 0) consider(s.reps.toDouble());
      }
      return best;
  }
}

/// Nejlepší výkon cviku před daným tréninkem — s čím se porovnává nový
/// osobní rekord.
class PreviousBest {
  const PreviousBest({this.oneRepMax, this.reps});

  /// Nejvyšší odhad 1RM z dřívějších tréninků; null u cviků bez váhy.
  final double? oneRepMax;

  /// Nejvíc opakování v jedné sérii z dřívějších tréninků.
  final int? reps;

  /// Cvik se před tréninkem ještě necvičil.
  bool get isEmpty => oneRepMax == null && reps == null;
}

/// Nejlepší výkon z historie [history] před tréninkem [sessionId], který
/// začal v [before]. Vrací null, když to z historie nejde poznat: načítá se
/// jen [limit] posledních záznamů, a když je historie plná, mohl starší
/// (i lepší) výkon ležet za limitem a porovnání by rozdíl nadsadilo.
PreviousBest? previousBest(
  List<ExerciseHistoryEntry> history, {
  required String sessionId,
  required DateTime before,
  int limit = 100,
}) {
  if (history.length >= limit) return null;
  double? oneRepMax;
  int? reps;
  for (final entry in history) {
    if (entry.sessionId == sessionId || !entry.startedAt.isBefore(before)) {
      continue;
    }
    for (final set in entry.exercise.sets) {
      final e1rm = estimatedOneRepMax(set.weight, set.reps);
      if (e1rm != null && (oneRepMax == null || e1rm > oneRepMax)) {
        oneRepMax = e1rm;
      }
      if (set.reps > 0 && (reps == null || set.reps > reps)) reps = set.reps;
    }
  }
  return PreviousBest(oneRepMax: oneRepMax, reps: reps);
}
