import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/presentation/widgets/time_wheel_picker.dart';

void main() {
  testWidgets('ukáže výchozí čas a uloží posunuté hodiny', (tester) async {
    TimeOfDay? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showTimeWheelPicker(
                context,
                initialTime: const TimeOfDay(hour: 22, minute: 35),
                title: 'Čas připomínky',
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Čas připomínky'), findsOneWidget);
    expect(find.text('22'), findsOneWidget);
    expect(find.text('35'), findsOneWidget);

    // O dvě položky nahoru: 22 → 00 (kolečko je nekonečné).
    await tester.drag(
      find.byKey(const ValueKey('hours')),
      const Offset(0, -96),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Uložit'));
    await tester.pumpAndSettle();

    expect(result, const TimeOfDay(hour: 0, minute: 35));
  });

  testWidgets('Zrušit nic nevrací', (tester) async {
    TimeOfDay? result = const TimeOfDay(hour: 1, minute: 1);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showTimeWheelPicker(
                context,
                initialTime: const TimeOfDay(hour: 7, minute: 0),
                title: 'Čas připomínky',
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Zrušit'));
    await tester.pumpAndSettle();

    expect(result, isNull);
  });
}
