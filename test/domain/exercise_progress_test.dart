import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/exercise_progress.dart';
import 'package:gym_log/domain/entities/workout_session.dart';

ExerciseHistoryEntry _entry(DateTime date, List<(double?, int)> sets) {
  return ExerciseHistoryEntry(
    sessionId: date.toIso8601String(),
    routineName: 'Push',
    startedAt: date,
    exercise: WorkoutExercise(
      exerciseId: 'bench',
      exerciseName: 'Bench press',
      sets: [
        for (final (i, (weight, reps)) in sets.indexed)
          LoggedSet(setNumber: i + 1, reps: reps, weight: weight),
      ],
    ),
  );
}

void main() {
  // Historie chodí ze serveru od nejnovějšího.
  final history = [
    _entry(DateTime(2026, 3, 10), [(90, 5), (100, 1)]),
    _entry(DateTime(2026, 3, 3), [(80, 8), (85, 5)]),
    _entry(DateTime(2026, 2, 24), [(null, 12)]),
  ];

  test('body jsou od nejstaršího tréninku', () {
    final points = exerciseProgress(history, ProgressMetric.maxWeight);
    expect(points.map((p) => p.date), [
      DateTime(2026, 3, 3),
      DateTime(2026, 3, 10),
    ]);
  });

  test('1RM bere nejlepší sérii tréninku', () {
    final points = exerciseProgress(history, ProgressMetric.oneRepMax);
    // 80 × (1 + 8/30) = 101,33 > 85 × (1 + 5/30) = 99,17
    expect(points.first.value, 101.33);
    // 90 × (1 + 5/30) = 105 > 100 (jedno opakování)
    expect(points.last.value, 105);
  });

  test('objem sčítá váha × opakování, série bez váhy vynechá', () {
    final points = exerciseProgress(history, ProgressMetric.volume);
    expect(points.first.value, 80 * 8 + 85 * 5);
    expect(points.last.value, 90 * 5 + 100 * 1);
  });

  test('opakování mají hodnotu i bez váhy', () {
    final points = exerciseProgress(history, ProgressMetric.maxReps);
    expect(points.map((p) => p.value), [12, 8, 5]);
  });

  test('cvik s vlastní vahou nemá váhy', () {
    expect(historyHasWeights(history), isTrue);
    expect(historyHasWeights([history.last]), isFalse);
  });

  group('zbývající čas pauzy', () {
    final end = DateTime(2026, 1, 1, 12);

    test('zaokrouhluje nahoru na celé sekundy', () {
      expect(
        restSecondsLeft(end, end.subtract(const Duration(milliseconds: 100))),
        1,
      );
      expect(
        restSecondsLeft(end, end.subtract(const Duration(seconds: 90))),
        90,
      );
    });

    test('po konci je nula, ne záporné číslo', () {
      expect(restSecondsLeft(end, end), 0);
      expect(restSecondsLeft(end, end.add(const Duration(minutes: 5))), 0);
    });
  });

  group('previousBest', () {
    test('bere jen tréninky před rekordním', () {
      final best = previousBest(
        history,
        sessionId: DateTime(2026, 3, 10).toIso8601String(),
        before: DateTime(2026, 3, 10),
      )!;
      // 85 × 5 → Epley 99,17; 80 × 8 → 101,33.
      expect(best.oneRepMax, closeTo(101.33, 0.01));
      expect(best.reps, 12);
      expect(best.isEmpty, isFalse);
    });

    test('první trénink cviku nemá s čím srovnávat', () {
      final best = previousBest(
        history,
        sessionId: DateTime(2026, 2, 24).toIso8601String(),
        before: DateTime(2026, 2, 24),
      )!;
      expect(best.isEmpty, isTrue);
    });

    test('plný limit bez dřívějšího tréninku znamená neznámo', () {
      expect(
        previousBest(
          history,
          sessionId: DateTime(2026, 2, 24).toIso8601String(),
          before: DateTime(2026, 2, 24),
          limit: 3,
        ),
        isNull,
      );
    });

    test('plná historie i s dřívějšími tréninky neporovnává', () {
      // Starší (i lepší) výkon mohl ležet za limitem načtené historie.
      expect(
        previousBest(
          history,
          sessionId: DateTime(2026, 3, 10).toIso8601String(),
          before: DateTime(2026, 3, 10),
          limit: history.length,
        ),
        isNull,
      );
    });
  });
}
