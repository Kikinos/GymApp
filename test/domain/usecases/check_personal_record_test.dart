import 'package:flutter_test/flutter_test.dart';

import 'package:gym_log/core/utils/one_rep_max.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/domain/usecases/check_personal_record.dart';

LoggedSet _set({required int reps, double? weight}) => LoggedSet(
      id: '1',
      sessionId: 's1',
      exerciseId: 'ex1',
      exerciseName: 'Bench',
      setNumber: 1,
      reps: reps,
      weight: weight,
    );

PersonalRecord _pr({required int reps, double? weight}) => PersonalRecord(
      id: 'pr1',
      userId: 'u1',
      exerciseId: 'ex1',
      exerciseName: 'Bench',
      weight: weight,
      reps: reps,
      estimated1rm: estimatedOneRepMax(weight, reps),
      achievedAt: DateTime(2026, 1, 1),
    );

void main() {
  const checker = CheckPersonalRecord();

  group('estimatedOneRepMax', () {
    test('jedno opakování je přímo váha', () {
      expect(estimatedOneRepMax(140, 1), 140);
    });

    test('Epleyho vzorec, zaokrouhleno na setiny', () {
      expect(estimatedOneRepMax(100, 10), 133.33);
      expect(estimatedOneRepMax(120, 3), 132);
    });

    test('bez váhy nebo opakování nic neodhaduje', () {
      expect(estimatedOneRepMax(null, 10), isNull);
      expect(estimatedOneRepMax(0, 10), isNull);
      expect(estimatedOneRepMax(100, 0), isNull);
    });
  });

  group('CheckPersonalRecord', () {
    test('první série cviku je rekord', () {
      expect(checker(set: _set(reps: 10, weight: 60)), isTrue);
    });

    test('série s nulou opakování rekord není', () {
      expect(checker(set: _set(reps: 0, weight: 200)), isFalse);
    });

    test('vyšší 1RM je rekord', () {
      final pr = _pr(reps: 8, weight: 90);
      expect(checker(set: _set(reps: 8, weight: 100), currentPr: pr), isTrue);
    });

    test('vyšší váha s nižším 1RM rekord není', () {
      // 100 × 10 ≈ 133,3 kg 1RM; 120 × 3 ≈ 132 kg.
      final pr = _pr(reps: 10, weight: 100);
      expect(checker(set: _set(reps: 3, weight: 120), currentPr: pr), isFalse);
    });

    test('nižší váha s více opakováními může být rekord', () {
      final pr = _pr(reps: 3, weight: 120);
      expect(checker(set: _set(reps: 10, weight: 100), currentPr: pr), isTrue);
    });

    test('vyrovnání rekordu není nový rekord', () {
      final pr = _pr(reps: 10, weight: 100);
      expect(checker(set: _set(reps: 10, weight: 100), currentPr: pr), isFalse);
    });

    test('bez váhy rozhoduje počet opakování', () {
      final pr = _pr(reps: 12);
      expect(checker(set: _set(reps: 15), currentPr: pr), isTrue);
      expect(checker(set: _set(reps: 12), currentPr: pr), isFalse);
    });

    test('série bez váhy nepřekoná rekord s váhou', () {
      final pr = _pr(reps: 5, weight: 20);
      expect(checker(set: _set(reps: 30), currentPr: pr), isFalse);
    });
  });
}
