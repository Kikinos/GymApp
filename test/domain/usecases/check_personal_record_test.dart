import 'package:flutter_test/flutter_test.dart';

import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/domain/usecases/check_personal_record.dart';

void main() {
  const checker = CheckPersonalRecord();

  test('detects new PR when weight exceeds previous', () {
    const set = LoggedSet(
      id: '1',
      sessionId: 's1',
      exerciseId: 'ex1',
      exerciseName: 'Bench',
      setNumber: 1,
      reps: 8,
      weight: 100,
    );
    final pr = PersonalRecord(
      id: 'pr1',
      userId: 'u1',
      exerciseId: 'ex1',
      exerciseName: 'Bench',
      maxWeight: 90,
      maxReps: 8,
      achievedAt: DateTime(2025, 1, 1),
    );

    expect(checker(set: set, currentPr: pr), isTrue);
  });

  test('no PR when weight is lower', () {
    const set = LoggedSet(
      id: '1',
      sessionId: 's1',
      exerciseId: 'ex1',
      exerciseName: 'Bench',
      setNumber: 1,
      reps: 8,
      weight: 80,
    );
    final pr = PersonalRecord(
      id: 'pr1',
      userId: 'u1',
      exerciseId: 'ex1',
      exerciseName: 'Bench',
      maxWeight: 90,
      maxReps: 8,
      achievedAt: DateTime(2025, 1, 1),
    );

    expect(checker(set: set, currentPr: pr), isFalse);
  });

  test('first logged set is PR when no previous record', () {
    const set = LoggedSet(
      id: '1',
      sessionId: 's1',
      exerciseId: 'ex1',
      exerciseName: 'Bench',
      setNumber: 1,
      reps: 10,
      weight: 60,
    );

    expect(checker(set: set, currentPr: null), isTrue);
  });
}
