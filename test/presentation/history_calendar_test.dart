import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/presentation/widgets/history_calendar.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('cs'));

  final today = DateTime(2026, 12, 29);

  Future<({List<DateTime> taps, List<DateTime> months})> pump(
    WidgetTester tester, {
    required DateTime month,
    Map<DateTime, int> counts = const {},
  }) async {
    final taps = <DateTime>[];
    final months = <DateTime>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: HistoryCalendar(
              month: month,
              counts: counts,
              today: today,
              onDayTap: taps.add,
              onMonthChanged: months.add,
            ),
          ),
        ),
      ),
    );
    return (taps: taps, months: months);
  }

  testWidgets('klepnout jde jen na den s tréninkem', (tester) async {
    final calls = await pump(
      tester,
      month: DateTime(2026, 12),
      counts: {DateTime(2026, 12, 3): 1},
    );

    expect(find.text('Prosinec 2026'), findsOneWidget);

    await tester.tap(find.text('3'));
    await tester.tap(find.text('5'));
    await tester.pump();

    expect(calls.taps, [DateTime(2026, 12, 3)]);
  });

  testWidgets('víc tréninků v jednom dni ukáže jejich počet', (tester) async {
    await pump(
      tester,
      month: DateTime(2026, 12),
      counts: {DateTime(2026, 12, 10): 3},
    );

    // „3“ je jednou den 3. a jednou odznak u 10.
    expect(find.text('3'), findsNWidgets(2));
    // Čtečka obrazovky přečte datum i počet tréninků.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Semantics &&
            w.properties.label == '10. prosince, 3 tréninky' &&
            (w.properties.button ?? false),
      ),
      findsOneWidget,
    );
  });

  testWidgets('v aktuálním měsíci nejde dopředu, dozadu ano', (tester) async {
    final calls = await pump(tester, month: DateTime(2026, 12));

    final next = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(AppStrings.nextMonth),
        matching: find.byType(IconButton),
      ),
    );
    expect(next.onPressed, isNull);

    await tester.tap(find.byTooltip(AppStrings.previousMonth));
    expect(calls.months, [DateTime(2026, 11)]);
  });

  testWidgets('ze staršího měsíce jde přejít na novější', (tester) async {
    final calls = await pump(tester, month: DateTime(2026, 11));

    await tester.tap(find.byTooltip(AppStrings.nextMonth));
    expect(calls.months, [DateTime(2026, 12)]);
  });
}
