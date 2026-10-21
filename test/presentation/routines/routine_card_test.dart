import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/presentation/screens/routines/widgets/routine_card.dart';

void main() {
  testWidgets('RoutineCard displays name and exercise count', (tester) async {
    final routine = Routine(
      id: 'r1',
      userId: 'u1',
      name: 'Leg Day',
      createdAt: DateTime(2025, 1, 1),
      updatedAt: DateTime(2025, 6, 1),
      exercises: [
        const RoutineExercise(
          id: 'e1',
          exerciseId: 'ex1',
          exerciseName: 'Squat',
          orderIndex: 0,
        ),
        const RoutineExercise(
          id: 'e2',
          exerciseId: 'ex2',
          exerciseName: 'Lunge',
          orderIndex: 1,
        ),
      ],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: RoutineCard(
            routine: routine,
            onTap: () {},
            onDelete: () {},
          ),
        ),
      ),
    );

    expect(find.text('Leg Day'), findsOneWidget);
    // Správné české skloňování je „2 cviky", ne „2 cviků".
    expect(find.textContaining('2 cviky'), findsOneWidget);
  });
}
