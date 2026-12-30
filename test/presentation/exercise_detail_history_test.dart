import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/presentation/providers/exercise_provider.dart';
import 'package:gym_log/presentation/providers/history_provider.dart';
import 'package:gym_log/presentation/screens/exercises/exercise_detail_screen.dart';
import 'package:gym_log/presentation/widgets/history_calendar.dart';
import 'package:intl/date_symbol_data_local.dart';

ExerciseHistoryEntry _entry(String sessionId, DateTime startedAt) =>
    ExerciseHistoryEntry(
      sessionId: sessionId,
      routineName: 'Push den',
      startedAt: startedAt,
      exercise: const WorkoutExercise(
        exerciseId: 'ex1',
        exerciseName: 'Bench Press',
        sets: [LoggedSet(setNumber: 1, reps: 8, weight: 60)],
      ),
    );

void main() {
  setUpAll(() => initializeDateFormatting('cs'));

  final entries = [
    _entry('s3', DateTime(2026, 12, 15, 20)),
    _entry('s2', DateTime(2026, 12, 15, 18)),
    _entry('s1', DateTime(2026, 12, 8, 18)),
  ];

  Future<GoRouter> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 892);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/start',
      routes: [
        GoRoute(
          path: '/start',
          builder: (context, state) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => context.push('/exercise/ex1'),
                child: const Text('open'),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/exercise/:id',
          builder: (context, state) =>
              ExerciseDetailScreen(exerciseId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/session/:id',
          builder: (context, state) =>
              Scaffold(body: Text('session ${state.pathParameters['id']}')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          exerciseDetailProvider.overrideWith((ref, id) async => null),
          exerciseProgressProvider.overrideWith((ref, id) async => entries),
          exerciseHistoryMonthProvider
              .overrideWith((ref, key) async => entries),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> openHistoryTab(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppStrings.exerciseHistory));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryCalendar), findsOneWidget);
  }

  testWidgets('den s jedním tréninkem otevře detail tréninku', (tester) async {
    await pump(tester);
    await openHistoryTab(tester);
    expect(find.text('Prosinec 2026'), findsOneWidget);

    await tester.tap(find.text('8'));
    await tester.pumpAndSettle();
    expect(find.text('session s1'), findsOneWidget);
  });

  testWidgets('den s víc tréninky otevře panel s oběma', (tester) async {
    await pump(tester);
    await openHistoryTab(tester);

    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    expect(find.textContaining(AppStrings.workoutsOnDay), findsOneWidget);
  });

  testWidgets('záložky fungují i při druhé návštěvě cviku', (tester) async {
    final router = await pump(tester);
    await openHistoryTab(tester);
    router.pop();
    await tester.pumpAndSettle();
    await openHistoryTab(tester);

    await tester.tap(find.text('8'));
    await tester.pumpAndSettle();
    expect(find.text('session s1'), findsOneWidget);
  });
}
