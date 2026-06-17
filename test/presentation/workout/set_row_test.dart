import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/presentation/screens/workout/widgets/set_row.dart';

void main() {
  testWidgets('SetRow shows checkmark when completed', (tester) async {
    const set = ActiveSet(
      id: 'set-1',
      setNumber: 1,
      reps: 10,
      weight: 60,
      isCompleted: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SetRow(
            set: set,
            useLbs: false,
            isNewPr: false,
            onComplete: () {},
            onRepsChanged: (_) {},
            onWeightChanged: (_) {},
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.check_circle), findsOneWidget);
  });
}
