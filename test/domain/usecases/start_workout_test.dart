import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/domain/repositories/workout_repository.dart';
import 'package:gym_log/domain/usecases/check_personal_record.dart';
import 'package:gym_log/domain/usecases/start_workout.dart';

class MockWorkoutRepository extends Mock implements WorkoutRepository {}

void main() {
  late MockWorkoutRepository repository;
  late StartWorkout startWorkout;

  setUp(() {
    repository = MockWorkoutRepository();
    startWorkout = StartWorkout(repository);
  });

  test('StartWorkout creates active workout state from routine', () async {
    final routine = Routine(
      id: 'routine-1',
      userId: 'user-1',
      name: 'Push Day',
      createdAt: DateTime(2025, 1, 1),
      updatedAt: DateTime(2025, 1, 1),
      exercises: [
        const RoutineExercise(
          id: 'ex-1',
          exerciseId: 'EIeI8Vf',
          exerciseName: 'Bench Press',
          orderIndex: 0,
          sets: [
            RoutineSetPlan(id: 's1', reps: 10),
            RoutineSetPlan(id: 's2', reps: 10),
            RoutineSetPlan(id: 's3', reps: 10),
          ],
        ),
      ],
    );

    when(() => repository.startWorkout(
          userId: any(named: 'userId'),
          routineId: any(named: 'routineId'),
          routineName: any(named: 'routineName'),
          exercises: any(named: 'exercises'),
        )).thenAnswer((_) async => WorkoutSession(
          id: 'session-1',
          userId: 'user-1',
          routineId: 'routine-1',
          routineName: 'Push Day',
          startedAt: DateTime(2025, 6, 17),
        ));

    final state = await startWorkout(userId: 'user-1', routine: routine);

    expect(state.sessionId, 'session-1');
    expect(state.routineName, 'Push Day');
    expect(state.exercises.length, 1);
    expect(state.exercises.first.sets.length, 3);
  });
}
