import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/domain/entities/exercise_progress.dart';
import 'package:gym_log/presentation/widgets/empty_state.dart';
import 'package:gym_log/presentation/widgets/progress_chart.dart';
import 'package:gym_log/presentation/widgets/record_badge.dart';
import 'package:intl/date_symbol_data_local.dart';

Widget _wrap(Widget child) => MaterialApp(
      theme: ThemeData.dark(),
      home: Scaffold(body: child),
    );

void main() {
  setUpAll(() => initializeDateFormatting('cs'));

  testWidgets('prázdný stav ukáže zprávu, nápovědu a akci', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      _wrap(
        EmptyState(
          message: 'Zatím žádné rutiny.',
          hint: 'Rutina je šablona tréninku.',
          actionLabel: 'Nová rutina',
          onAction: () => tapped = true,
        ),
      ),
    );
    expect(find.text('Zatím žádné rutiny.'), findsOneWidget);
    expect(find.text('Rutina je šablona tréninku.'), findsOneWidget);
    await tester.tap(find.text('Nová rutina'));
    expect(tapped, isTrue);
  });

  testWidgets('odznak rekordu: jeden bez čísla, víc s počtem', (tester) async {
    await tester.pumpWidget(_wrap(const RecordBadge(count: 1)));
    expect(find.text('PR'), findsOneWidget);
    await tester.pumpWidget(_wrap(const RecordBadge(count: 3)));
    expect(find.text('3× PR'), findsOneWidget);
  });

  testWidgets('graf ukáže poslední hodnotu a po klepnutí vybraný bod',
      (tester) async {
    final points = [
      ProgressPoint(date: DateTime(2026, 1, 5), value: 80),
      ProgressPoint(date: DateTime(2026, 1, 12), value: 85),
      ProgressPoint(date: DateTime(2026, 1, 19), value: 90),
    ];
    await tester.pumpWidget(
      _wrap(
        Padding(
          padding: const EdgeInsets.all(16),
          child: ProgressChart(
            points: points,
            formatValue: (v) => '${v.round()} kg',
          ),
        ),
      ),
    );
    // Nad grafem je hodnota posledního tréninku.
    expect(find.text('90 kg'), findsOneWidget);

    // Klepnutí k levému okraji vybere první trénink.
    final chart = find.byType(CustomPaint).last;
    final topLeft = tester.getTopLeft(chart);
    await tester.tapAt(topLeft + const Offset(4, 40));
    await tester.pump();
    expect(find.text('80 kg'), findsOneWidget);
  });
}
