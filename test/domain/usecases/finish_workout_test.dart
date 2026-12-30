import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/domain/repositories/workout_repository.dart';
import 'package:gym_log/domain/usecases/finish_workout.dart';
import 'package:mocktail/mocktail.dart';

class _MockWorkoutRepository extends Mock implements WorkoutRepository {}

void main() {
  test('trénink bez odškrtnuté série se na server neposílá', () async {
    final repo = _MockWorkoutRepository();
    final state = ActiveWorkoutState(
      sessionId: 's1',
      routineId: 'r1',
      routineName: 'Push',
      startedAt: DateTime(2026),
      exercises: const [
        ActiveExercise(
          id: 'e1',
          exerciseId: 'bench',
          exerciseName: 'Bench',
          sets: [ActiveSet(id: 'a', setNumber: 1, reps: 10)],
        ),
      ],
    );

    await expectLater(
      FinishWorkout(repo)(state: state, userId: 'u1'),
      throwsStateError,
    );
    verifyZeroInteractions(repo);
  });

  group('ručně upravená délka', () {
    late _MockWorkoutRepository repo;
    final startedAt = DateTime.now().subtract(const Duration(hours: 3));
    final state = ActiveWorkoutState(
      sessionId: 's1',
      routineId: 'r1',
      routineName: 'Push',
      startedAt: startedAt,
      elapsedSeconds: 3 * 3600,
      exercises: const [
        ActiveExercise(
          id: 'e1',
          exerciseId: 'bench',
          exerciseName: 'Bench',
          sets: [
            ActiveSet(id: 'a', setNumber: 1, reps: 10, isCompleted: true),
          ],
        ),
      ],
    );

    setUpAll(() {
      registerFallbackValue(
        WorkoutSession(
          id: 'x',
          userId: 'u',
          routineName: 'x',
          startedAt: DateTime(2026),
        ),
      );
    });

    setUp(() {
      repo = _MockWorkoutRepository();
      when(
        () => repo.finishWorkout(
          session: any(named: 'session'),
          exercises: any(named: 'exercises'),
        ),
      ).thenAnswer(
        (inv) async => inv.namedArguments[#session] as WorkoutSession,
      );
      when(() => repo.clearDraft()).thenAnswer((_) async {});
    });

    test('zkrácená délka posune konec tréninku', () async {
      final saved = await FinishWorkout(repo)(
        state: state,
        userId: 'u1',
        durationSeconds: 3600,
      );
      expect(saved.durationSeconds, 3600);
      expect(saved.finishedAt, startedAt.add(const Duration(hours: 1)));
    });

    test('bez úpravy platí stopky a konec je teď', () async {
      final before = DateTime.now();
      final saved = await FinishWorkout(repo)(state: state, userId: 'u1');
      expect(saved.durationSeconds, 3 * 3600);
      expect(saved.finishedAt!.isBefore(before), isFalse);
    });

    test('delší délka než uplynulý čas nepřesune konec do budoucna', () async {
      final saved = await FinishWorkout(repo)(
        state: state,
        userId: 'u1',
        durationSeconds: 5 * 3600,
      );
      expect(saved.durationSeconds, 5 * 3600);
      expect(saved.finishedAt!.isAfter(DateTime.now()), isFalse);
    });
  });
}
