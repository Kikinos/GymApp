import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/presentation/screens/workout/widgets/workout_summary_sheet.dart';

ActiveWorkoutState _workout({
  required bool anyCompleted,
  int elapsedSeconds = 0,
}) =>
    ActiveWorkoutState(
      sessionId: 's1',
      elapsedSeconds: elapsedSeconds,
      routineId: 'r1',
      routineName: 'Push',
      startedAt: DateTime(2026),
      exercises: [
        ActiveExercise(
          id: 'e1',
          exerciseId: 'bench',
          exerciseName: 'Bench',
          sets: [
            ActiveSet(
              id: 'a',
              setNumber: 1,
              reps: 10,
              isCompleted: anyCompleted,
            ),
          ],
        ),
      ],
    );

/// Otevře shrnutí; s čím se zavřelo, dostane [onResult].
Future<void> _open(
  WidgetTester tester,
  ActiveWorkoutState state,
  void Function(WorkoutSummaryResult?) onResult,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => onResult(
              await showModalBottomSheet<WorkoutSummaryResult>(
                context: context,
                isScrollControlled: true,
                builder: (_) => WorkoutSummarySheet(state: state),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('prázdný trénink jde jen zahodit, bez potvrzování',
      (tester) async {
    WorkoutSummaryResult? result;
    await _open(tester, _workout(anyCompleted: false), (r) => result = r);

    expect(find.text(AppStrings.emptyWorkoutInfo), findsOneWidget);
    expect(find.text(AppStrings.finishWorkout), findsNothing);

    await tester.tap(find.text(AppStrings.discardWorkout));
    await tester.pumpAndSettle();

    expect(result?.discard, isTrue);
  });

  testWidgets('zahození odcvičeného tréninku se potvrzuje', (tester) async {
    WorkoutSummaryResult? result;
    await _open(tester, _workout(anyCompleted: true), (r) => result = r);

    expect(find.text(AppStrings.finishWorkout), findsOneWidget);

    await tester.tap(find.text(AppStrings.discardWorkout));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.discardWorkoutTitle), findsOneWidget);

    // Zrušení nechá shrnutí otevřené.
    await tester.tap(find.text(AppStrings.cancel));
    await tester.pumpAndSettle();
    expect(result, isNull);
    expect(find.text(AppStrings.finishWorkout), findsOneWidget);

    await tester.tap(find.text(AppStrings.discardWorkout));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.discard));
    await tester.pumpAndSettle();

    expect(result?.discard, isTrue);
  });

  testWidgets('dokončení vrací poznámku a nezahazuje', (tester) async {
    WorkoutSummaryResult? result;
    await _open(tester, _workout(anyCompleted: true), (r) => result = r);

    await tester.enterText(find.byType(TextField), ' Dobrý trénink ');
    await tester.tap(find.text(AppStrings.finishWorkout));
    await tester.pumpAndSettle();

    expect(result?.discard, isFalse);
    expect(result?.notes, 'Dobrý trénink');
    expect(result?.durationSeconds, isNull, reason: 'délka podle stopek');
  });

  testWidgets('ručně opravená délka se vrátí ve výsledku', (tester) async {
    WorkoutSummaryResult? result;
    // Stopky běžely 5 h 10 min (zapomenuté ukončení).
    await _open(
      tester,
      _workout(anyCompleted: true, elapsedSeconds: 5 * 3600 + 10 * 60),
      (r) => result = r,
    );

    await tester.tap(find.byTooltip(AppStrings.editWorkoutDuration));
    await tester.pumpAndSettle();
    expect(find.text(AppStrings.workoutDuration), findsOneWidget);

    // O dvě položky dolů: 5 h → 3 h.
    await tester.drag(
      find.byKey(const ValueKey('hours')),
      const Offset(0, 96),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.save));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.durationEdited), findsOneWidget);

    await tester.tap(find.text(AppStrings.finishWorkout));
    await tester.pumpAndSettle();

    expect(result?.durationSeconds, 3 * 3600 + 10 * 60);
  });
}
