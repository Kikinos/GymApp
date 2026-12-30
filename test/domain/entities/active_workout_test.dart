import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/routine.dart';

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

  group('toWorkoutExercises', () {
    test('uloží jen odškrtnuté série, číslované bez děr', () {
      final state = workout([
        const ActiveExercise(
          id: 'e1',
          exerciseId: 'bench',
          exerciseName: 'Bench',
          sets: [
            ActiveSet(id: 'a', setNumber: 1, reps: 10, isCompleted: true),
            ActiveSet(id: 'b', setNumber: 2, reps: 10),
            ActiveSet(id: 'c', setNumber: 3, reps: 8, isCompleted: true),
          ],
        ),
        const ActiveExercise(
          id: 'e2',
          exerciseId: 'squat',
          exerciseName: 'Squat',
          sets: [ActiveSet(id: 'd', setNumber: 1, reps: 5, isCompleted: true)],
        ),
      ]);

      final exercises = state.toWorkoutExercises(finishedAt: finishedAt);

      expect(exercises.map((e) => (e.position, e.exerciseId)), [
        (0, 'bench'),
        (1, 'squat'),
      ]);
      expect(
        exercises.first.sets.map((s) => (s.setNumber, s.reps)),
        [(1, 10), (2, 8)],
      );
    });

    test('cvik bez odškrtnuté série se neuloží ani s poznámkou', () {
      final state = workout([
        const ActiveExercise(
          id: 'e1',
          exerciseId: 'dips',
          exerciseName: 'Dips',
          // Poznámka ke cviku se ukládá zvlášť (exercise_notes).
          note: 'Bolelo rameno',
          sets: [ActiveSet(id: 'a', setNumber: 1, reps: 10)],
        ),
        const ActiveExercise(
          id: 'e2',
          exerciseId: 'squat',
          exerciseName: 'Squat',
          sets: [ActiveSet(id: 'b', setNumber: 1, reps: 5, isCompleted: true)],
        ),
      ]);

      final exercises = state.toWorkoutExercises(finishedAt: finishedAt);

      expect(exercises.map((e) => (e.position, e.exerciseId)), [
        (0, 'squat'),
      ]);
    });

    test('čas série je okamžik odškrtnutí, u starších konceptů konec tréninku',
        () {
      final state = workout([
        ActiveExercise(
          id: 'e1',
          exerciseId: 'bench',
          exerciseName: 'Bench',
          sets: [
            const ActiveSet(id: 'a', setNumber: 1, reps: 10)
                .markCompleted(completedAt),
            const ActiveSet(
              id: 'b',
              setNumber: 2,
              reps: 10,
              isCompleted: true,
            ),
          ],
        ),
      ]);

      final sets = state.toWorkoutExercises(finishedAt: finishedAt).first.sets;

      expect(sets[0].loggedAt, completedAt);
      expect(sets[1].loggedAt, finishedAt);
    });
  });

  test('další série je první neodškrtnutá v pořadí tréninku', () {
    const done = ActiveSet(id: 'a', setNumber: 1, reps: 5, isCompleted: true);
    const todo = ActiveSet(id: 'b', setNumber: 2, reps: 5);

    expect(
      nextIncompleteSet(const [
        ActiveExercise(
          id: 'e1',
          exerciseId: 'x',
          exerciseName: 'X',
          sets: [
            done,
          ],
        ),
        ActiveExercise(
          id: 'e2',
          exerciseId: 'y',
          exerciseName: 'Y',
          sets: [
            done,
            todo,
          ],
        ),
      ]),
      (exercise: 1, set: 1),
    );
    expect(
      nextIncompleteSet(const [
        ActiveExercise(
          id: 'e1',
          exerciseId: 'x',
          exerciseName: 'X',
          sets: [
            done,
          ],
        ),
      ]),
      isNull,
    );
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

  group('změny oproti rutině', () {
    final routine = Routine(
      id: 'routine',
      userId: 'u1',
      name: 'Push',
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
      exercises: const [
        RoutineExercise(
          id: 'r1',
          exerciseId: 'bench',
          exerciseName: 'Bench',
          orderIndex: 0,
          sets: [
            RoutineSetPlan(id: 'p1', reps: 10, weight: 60),
            RoutineSetPlan(id: 'p2', reps: 8, weight: 70),
          ],
        ),
        RoutineExercise(
          id: 'r2',
          exerciseId: 'dips',
          exerciseName: 'Dips',
          orderIndex: 1,
          sets: [RoutineSetPlan(id: 'p3', reps: 12)],
        ),
      ],
    );

    ActiveWorkoutState started() => workout(
          routine.exercises.map((e) => e.toActiveExercise()).toList(),
        );

    test('trénink spuštěný z rutiny se od ní neliší', () {
      expect(started().structureDiffersFrom(routine), isFalse);
    });

    test('odcvičené hodnoty nejsou změna struktury', () {
      final state = started();
      final bench = state.exercises.first;
      final changed = state.copyWith(
        exercises: [
          bench.copyWith(
            note: 'Těžké',
            sets: [
              bench.sets.first.copyWith(weight: 65).markCompleted(finishedAt),
              bench.sets.last,
            ],
          ),
          state.exercises.last,
        ],
      );

      expect(changed.structureDiffersFrom(routine), isFalse);
    });

    test('přeřazení, odebrání série i nahrazení cviku jsou změna', () {
      final state = started();
      final bench = state.exercises.first;
      final dips = state.exercises.last;

      expect(
        state.copyWith(exercises: [dips, bench]).structureDiffersFrom(routine),
        isTrue,
      );
      expect(
        state.copyWith(
          exercises: [
            bench.copyWith(sets: [bench.sets.first]),
            dips,
          ],
        ).structureDiffersFrom(routine),
        isTrue,
      );
      expect(
        state.copyWith(
          exercises: [
            bench.copyWith(exerciseId: 'incline', exerciseName: 'Incline'),
            dips,
          ],
        ).structureDiffersFrom(routine),
        isTrue,
      );
    });

    test('propsání do rutiny zachová plán a převezme nové série a cviky', () {
      final state = started();
      final bench = state.exercises.first;
      final dips = state.exercises.last;
      final changed = state.copyWith(
        exercises: [
          // Dips přesunuté dopředu, bench s odebranou 1. sérií a novou sérií.
          dips,
          bench.copyWith(
            sets: [
              bench.sets.last.copyWith(weight: 75),
              const ActiveSet(id: 'new', setNumber: 2, reps: 5, weight: 80),
            ],
          ),
          const ActiveExercise(
            id: 'added',
            exerciseId: 'fly',
            exerciseName: 'Fly',
            sets: [ActiveSet(id: 'f1', setNumber: 1, reps: 15, weight: 12)],
          ),
        ],
      );

      final updated = changed.applyStructureTo(routine);

      expect(
        updated.exercises.map((e) => (e.orderIndex, e.id, e.exerciseId)),
        [(0, 'r2', 'dips'), (1, 'r1', 'bench'), (2, 'added', 'fly')],
      );
      // Série z plánu má plánovanou váhu (70), ne odcvičenou (75).
      expect(
        updated.exercises[1].sets.map((s) => (s.id, s.reps, s.weight)),
        [('p2', 8, 70.0), ('new', 5, 80.0)],
      );
      expect(updated.exercises[2].sets.single.weight, 12);
      expect(updated.id, routine.id);
      expect(updated.name, routine.name);
      expect(changed.structureDiffersFrom(updated), isFalse);
    });
  });
}
