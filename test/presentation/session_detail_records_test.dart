import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/presentation/screens/history/session_detail_screen.dart';

WorkoutExercise _bench(List<(double, int)> sets) => WorkoutExercise(
      exerciseId: 'bench',
      exerciseName: 'Bench press',
      sets: [
        for (final (i, (weight, reps)) in sets.indexed)
          LoggedSet(setNumber: i + 1, reps: reps, weight: weight),
      ],
    );

final _record = PersonalRecord(
  id: 'r1',
  userId: 'u1',
  exerciseId: 'bench',
  exerciseName: 'Bench press',
  achievedAt: DateTime(2026, 12, 29),
  weight: 100,
  reps: 5,
  estimated1rm: 116.67,
  sessionId: 's1',
);

void main() {
  group('assignRecords', () {
    test('opakovaný cvik: rekord dostane karta s rekordní sérií', () {
      final owners = assignRecords(
        [
          _bench([(80, 8)]),
          const WorkoutExercise(exerciseId: 'row', exerciseName: 'Row'),
          _bench([(90, 5), (100, 5)]),
        ],
        {'bench': _record},
      );
      expect(owners.keys, [2]);
    });

    test('bez shodné série dostane rekord první výskyt', () {
      final owners = assignRecords(
        [
          _bench([(80, 8)]),
          _bench([(70, 10)]),
        ],
        {'bench': _record},
      );
      expect(owners.keys, [0]);
    });

    test('cvik bez rekordu nedostane nic', () {
      expect(
        assignRecords(
          [
            _bench([(100, 5)]),
          ],
          const {},
        ),
        isEmpty,
      );
    });
  });
}
