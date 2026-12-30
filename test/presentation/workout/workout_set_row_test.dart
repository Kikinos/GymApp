import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/presentation/screens/workout/widgets/workout_set_row.dart';

Widget _wrap(Widget child) => MaterialApp(
      home: Scaffold(body: SizedBox(width: 380, child: child)),
    );

void main() {
  const set = ActiveSet(
    id: 'set-1',
    setNumber: 2,
    reps: 10,
    weight: 72.5,
    previousBest: '70×10',
  );

  testWidgets('popisek SÉRIE v hlavičce se nezalomí ani v úzkém okně',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: WorkoutSetHeader(useLbs: false),
          ),
        ),
      ),
    );

    // Jednořádkový popisek má stejnou výšku jako ostatní v hlavičce.
    expect(
      tester.getSize(find.text('SÉRIE')).height,
      tester.getSize(find.text('KG')).height,
    );
  });

  testWidgets('ukáže číslo série, minulý výkon a hodnoty', (tester) async {
    await tester.pumpWidget(
      _wrap(
        WorkoutSetRow(
          set: set,
          useLbs: false,
          isCurrent: true,
          onWeightChanged: (_) {},
          onRepsChanged: (_) {},
          onToggle: () {},
        ),
      ),
    );

    expect(find.text('2'), findsOneWidget);
    expect(find.text('70×10'), findsOneWidget);
    // Desetinná čárka podle češtiny.
    expect(find.text('72,5'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
  });

  testWidgets('váhu s desetinnou čárkou převede na kilogramy', (tester) async {
    double? weight;
    await tester.pumpWidget(
      _wrap(
        WorkoutSetRow(
          set: set,
          useLbs: false,
          isCurrent: false,
          onWeightChanged: (kg) => weight = kg,
          onRepsChanged: (_) {},
          onToggle: () {},
        ),
      ),
    );

    await tester.enterText(find.byType(TextField).first, '80,5');
    expect(weight, 80.5);
  });

  testWidgets(
    'rozepsaná hodnota se při překreslení nepřepíše',
    (tester) async {
      // Simulace tikajících stopek: rodič se překresluje, data série stejná.
      var tick = 0;
      late StateSetter rebuild;
      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return Column(
                children: [
                  Text('$tick'),
                  WorkoutSetRow(
                    set: set,
                    useLbs: false,
                    isCurrent: true,
                    onWeightChanged: (_) {},
                    onRepsChanged: (_) {},
                    onToggle: () {},
                  ),
                ],
              );
            },
          ),
        ),
      );

      final repsField = find.byType(TextField).last;
      await tester.tap(repsField);
      await tester.enterText(repsField, '1');
      rebuild(() => tick++);
      await tester.pump();

      // Dřív se controller vytvářel v build() a hodnota by se vrátila na 10.
      expect(find.widgetWithText(TextField, '1'), findsOneWidget);
    },
  );

  testWidgets('odškrtnutí volá callback', (tester) async {
    var toggled = 0;
    await tester.pumpWidget(
      _wrap(
        WorkoutSetRow(
          set: set,
          useLbs: false,
          isCurrent: true,
          onWeightChanged: (_) {},
          onRepsChanged: (_) {},
          onToggle: () => toggled++,
        ),
      ),
    );

    await tester.tap(find.byTooltip('Označit sérii jako hotovou'));
    expect(toggled, 1);
  });
}
