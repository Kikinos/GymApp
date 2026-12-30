import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/data/models/routine_model.dart';
import 'package:gym_log/data/models/workout_session_model.dart';

void main() {
  group('RoutineExerciseModel.fromJson', () {
    Map<String, dynamic> exercise(Map<String, dynamic> extra) => {
          'id': 'ex1',
          'exercise_id': 'bench',
          'exercise_name': 'Bench',
          'order_index': 0,
          ...extra,
        };

    test('série ze serveru (routine_exercise_sets) seřadí podle set_index', () {
      final model = RoutineExerciseModel.fromJson(
        exercise({
          'routine_exercise_sets': [
            {'id': 's2', 'set_index': 1, 'reps': 8, 'weight': 82.5},
            {'id': 's1', 'set_index': 0, 'reps': 10, 'weight': 80},
          ],
        }),
      );

      expect(model.sets.map((s) => s.id), ['s1', 's2']);
      expect(model.sets.first.weight, 80.0);
      expect(model.sets.last.reps, 8);
    });

    test('série z lokální cache (sets) se načtou ve stejném tvaru', () {
      final original = RoutineExerciseModel.fromJson(
        exercise({
          'routine_exercise_sets': [
            {'id': 's1', 'set_index': 0, 'reps': 5, 'weight': null},
          ],
        }),
      );

      final restored = RoutineExerciseModel.fromJson(original.toJson());

      expect(restored.sets.single.id, 's1');
      expect(restored.sets.single.reps, 5);
      expect(restored.sets.single.weight, isNull);
    });

    test('cvik bez sérií dostane jednu prázdnou', () {
      final model = RoutineExerciseModel.fromJson(
        exercise({'routine_exercise_sets': <dynamic>[]}),
      );

      expect(model.sets, hasLength(1));
      expect(model.sets.single.reps, isNull);
    });
  });

  group('WorkoutSessionModel.fromJson', () {
    final base = {
      'id': 's1',
      'user_id': 'u1',
      'routine_id': null,
      'routine_name': 'Push',
      'started_at': '2026-11-03T10:00:00Z',
      'finished_at': '2026-11-03T11:00:00Z',
      'duration_seconds': 3600,
      'notes': null,
    };

    test('počet sérií sečte workout_exercises(logged_sets(count))', () {
      final model = WorkoutSessionModel.fromJson({
        ...base,
        'workout_exercises': [
          {
            'logged_sets': [
              {'count': 3},
            ],
          },
          {
            'logged_sets': [
              {'count': 4},
            ],
          },
          // Cvik jen s poznámkou, bez sérií.
          {
            'logged_sets': [
              {'count': 0},
            ],
          },
        ],
      });

      expect(model.setCount, 7);
    });

    test('bez vnořeného selectu je počet sérií 0', () {
      expect(WorkoutSessionModel.fromJson(base).setCount, 0);
    });
  });

  test('PersonalRecordModel čte váhu a opakování rekordní série', () {
    final model = PersonalRecordModel.fromJson({
      'id': 'pr1',
      'user_id': 'u1',
      'exercise_id': 'bench',
      'exercise_name': 'Bench',
      'weight': 100,
      'reps': 5,
      'estimated_1rm': 116.67,
      'session_id': 's1',
      'achieved_at': '2026-11-03T10:30:00Z',
    });

    expect(model.weight, 100.0);
    expect(model.reps, 5);
    expect(model.estimated1rm, 116.67);
  });

  group('cviky v tréninku', () {
    final row = {
      'id': 'we1',
      'session_id': 's1',
      'position': 1,
      'exercise_id': 'bench',
      'exercise_name': 'Bench',
      'workout_sessions': {
        'routine_name': 'Push',
        'started_at': '2026-11-03T10:00:00Z',
      },
      'logged_sets': [
        {
          'id': 'b',
          'set_number': 2,
          'reps': 5,
          'weight': 90,
          'logged_at': '2026-11-03T10:20:00Z',
        },
        {
          'id': 'a',
          'set_number': 1,
          'reps': 8,
          'weight': 80,
          'logged_at': '2026-11-03T10:15:00Z',
        },
      ],
    };

    test('série seřadí podle čísla a spočítá nejlepší 1RM', () {
      final exercise = WorkoutExerciseModel.fromJson(row).toEntity();

      expect(exercise.position, 1);
      expect(exercise.sets.map((s) => s.setNumber), [1, 2]);
      // Epley: 90 × (1 + 5/30) = 105 > 80 × (1 + 8/30) ≈ 101,3
      expect(exercise.bestEstimated1rm, closeTo(105, 0.01));
    });

    test('historie cviku vezme rutinu a datum z vnořeného tréninku', () {
      final entry = ExerciseHistoryEntryModel.fromJson(row).toEntity();

      expect(entry.sessionId, 's1');
      expect(entry.routineName, 'Push');
      expect(entry.startedAt, DateTime.utc(2026, 11, 3, 10));
      expect(entry.exercise.sets, hasLength(2));
    });

    test('RPC dostane cvik se sériemi bez ID a pořadí (čísluje databáze)', () {
      final exercise = WorkoutExerciseModel.fromJson(row).toEntity();

      final json = WorkoutExerciseModel.toRpcJson(exercise);

      expect(json['exercise_id'], 'bench');
      expect(json.containsKey('note'), isFalse);
      expect(json.containsKey('position'), isFalse);
      expect(json['sets'], [
        {'reps': 8, 'weight': 80.0, 'logged_at': '2026-11-03T10:15:00.000Z'},
        {'reps': 5, 'weight': 90.0, 'logged_at': '2026-11-03T10:20:00.000Z'},
      ]);
    });
  });
}
