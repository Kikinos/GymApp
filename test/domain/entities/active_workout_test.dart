import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/domain/entities/active_workout.dart';

void main() {
  final finishedAt = DateTime.utc(2026, 11, 3, 11);
  final completedAt = DateTime.utc(2026, 11, 3, 10, 15);

  ActiveWorkoutState workout(List<ActiveExercise> exercises) =>
      ActiveWorkoutState(
        sessionId: 'session',
        routineId: 'routine',
        routineName: 'Push',
        startedAt: DateTime.utc(2026, 11, 3, 10),
        exercises: exercises,
      );

  test('uloží jen odškrtnuté série, číslované bez děr', () {
    final state = workout([
      const ActiveExercise(
        exerciseId: 'bench',
        exerciseName: 'Bench',
        sets: [
          ActiveSet(id: 'a', setNumber: 1, reps: 10, isCompleted: true),
          ActiveSet(id: 'b', setNumber: 2, reps: 10),
          ActiveSet(id: 'c', setNumber: 3, reps: 8, isCompleted: true),
        ],
      ),
      const ActiveExercise(
        exerciseId: 'squat',
        exerciseName: 'Squat',
        sets: [ActiveSet(id: 'd', setNumber: 1, reps: 5, isCompleted: true)],
      ),
    ]);

    final sets = state.toLoggedSets(finishedAt: finishedAt);

    expect(
      sets.map((s) => (s.exerciseOrder, s.setNumber, s.reps)),
      [(0, 1, 10), (0, 2, 8), (1, 1, 5)],
    );
  });

  test('čas série je okamžik odškrtnutí, u starších konceptů konec tréninku',
      () {
    final state = workout([
      ActiveExercise(
        exerciseId: 'bench',
        exerciseName: 'Bench',
        sets: [
          const ActiveSet(id: 'a', setNumber: 1, reps: 10)
              .markCompleted(completedAt),
          const ActiveSet(id: 'b', setNumber: 2, reps: 10, isCompleted: true),
        ],
      ),
    ]);

    final sets = state.toLoggedSets(finishedAt: finishedAt);

    expect(sets[0].loggedAt, completedAt);
    expect(sets[1].loggedAt, finishedAt);
  });

  test('zrušení odškrtnutí smaže čas i příznak rekordu', () {
    final set = const ActiveSet(id: 'a', setNumber: 1, reps: 10, weight: 80)
        .markCompleted(completedAt)
        .copyWith(isNewPr: true)
        .markUncompleted();

    expect(set.isCompleted, isFalse);
    expect(set.completedAt, isNull);
    expect(set.isNewPr, isFalse);
    expect(set.weight, 80);
  });
}
