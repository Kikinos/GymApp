import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/presentation/widgets/weekly_goal_stepper.dart';

void main() {
  Future<List<int>> pump(WidgetTester tester, int value) async {
    final changes = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: WeeklyGoalStepper(value: value, onChanged: changes.add),
          ),
        ),
      ),
    );
    return changes;
  }

  IconButton button(WidgetTester tester, String tooltip) => tester.widget(
        find.ancestor(
          of: find.byTooltip(tooltip),
          matching: find.byType(IconButton),
        ),
      );

  testWidgets('tlačítka mění cíl o jedna', (tester) async {
    final changes = await pump(tester, 4);
    expect(find.text('4'), findsOneWidget);

    await tester.tap(find.byTooltip(AppStrings.increaseGoal));
    await tester.tap(find.byTooltip(AppStrings.decreaseGoal));
    expect(changes, [5, 3]);
  });

  testWidgets('na hranicích rozsahu je tlačítko vypnuté', (tester) async {
    await pump(tester, 1);
    expect(button(tester, AppStrings.decreaseGoal).onPressed, isNull);
    expect(button(tester, AppStrings.increaseGoal).onPressed, isNotNull);

    await pump(tester, 7);
    expect(button(tester, AppStrings.increaseGoal).onPressed, isNull);
    expect(button(tester, AppStrings.decreaseGoal).onPressed, isNotNull);
  });
}
