import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/app_user.dart';
import 'package:gym_log/domain/entities/exercise.dart';
import 'package:gym_log/domain/repositories/exercise_note_repository.dart';
import 'package:gym_log/domain/repositories/workout_repository.dart';
import 'package:gym_log/presentation/providers/active_workout_provider.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockWorkoutRepository extends Mock implements WorkoutRepository {}

class _FakeDraft extends Fake implements ActiveWorkoutDraft {}

void main() {
  // Odškrtnutí série volá haptiku (platform channel).
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => registerFallbackValue(_FakeDraft()));

  late ProviderContainer container;
  late ActiveWorkoutNotifier notifier;
  late _FakeNoteRepository notes;
  late _MockWorkoutRepository repo;

  ActiveWorkoutState current() => container.read(activeWorkoutProvider)!;
  List<String> names() =>
      current().exercises.map((e) => e.exerciseName).toList();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = _MockWorkoutRepository();
    when(() => repo.saveDraft(any())).thenAnswer((_) async {});
    when(() => repo.clearDraft()).thenAnswer((_) async {});
    notes = _FakeNoteRepository();
    container = ProviderContainer(
      overrides: [
        workoutRepositoryProvider.overrideWith((ref) async => repo),
        exerciseNoteRepositoryProvider.overrideWithValue(notes),
        // Bez přihlášení (Supabase v testu neběží).
        currentUserProvider.overrideWithValue(null),
      ],
    );
    notifier = container.read(activeWorkoutProvider.notifier)
      ..init(
        ActiveWorkoutState(
          sessionId: 's1',
          routineId: 'r1',
          routineName: 'Push',
          startedAt: DateTime.now(),
          exercises: const [
            ActiveExercise(
              id: 'e1',
              exerciseId: 'bench',
              exerciseName: 'Bench',
              sets: [
                ActiveSet(id: 'a', setNumber: 1, reps: 10, isCompleted: true),
                ActiveSet(id: 'b', setNumber: 2, reps: 8),
                ActiveSet(id: 'c', setNumber: 3, reps: 6),
              ],
            ),
            ActiveExercise(id: 'e2', exerciseId: 'dips', exerciseName: 'Dips'),
            ActiveExercise(id: 'e3', exerciseId: 'fly', exerciseName: 'Fly'),
          ],
          newPrSetIds: const {'a'},
        ),
      );
  });

  tearDown(() => container.dispose());

  group('pauza mezi sériemi', () {
    test('počítá se od času konce a jde prodloužit i zkrátit', () {
      final before = DateTime.now();
      notifier.startRestManually();
      var rest = current().restTimer;
      expect(rest.isRunning, isTrue);
      expect(rest.secondsLeft, 90);
      expect(
        rest.endsAt!.difference(before).inSeconds,
        inInclusiveRange(89, 91),
      );

      notifier.adjustRest(15);
      rest = current().restTimer;
      expect(rest.secondsLeft, 105);
      expect(rest.isRunning, isTrue);

      notifier.adjustRest(-30);
      expect(current().restTimer.secondsLeft, 75);
    });

    test('zkrácení pod nulu pauzu ukončí', () {
      notifier
        ..startRestManually()
        ..adjustRest(-500);
      expect(current().restTimer.isRunning, isFalse);
      expect(current().restTimer.secondsLeft, 0);
    });

    test('přeskočení pauzu zastaví', () {
      notifier
        ..startRestManually()
        ..skipRest();
      expect(current().restTimer.isRunning, isFalse);
    });

    test('po obnovení konceptu pokračuje jen neskončená pauza', () {
      final base = current();
      notifier.restore(
        base.copyWith(
          restTimer: RestTimerState(
            secondsLeft: 50,
            isRunning: true,
            endsAt: DateTime.now().add(const Duration(seconds: 40)),
          ),
        ),
      );
      expect(current().restTimer.isRunning, isTrue);
      expect(current().restTimer.secondsLeft, inInclusiveRange(39, 40));

      notifier.restore(
        base.copyWith(
          restTimer: RestTimerState(
            secondsLeft: 50,
            isRunning: true,
            endsAt: DateTime.now().subtract(const Duration(minutes: 3)),
          ),
        ),
      );
      expect(current().restTimer.isRunning, isFalse);
    });
  });

  test('přesun cviku', () {
    notifier.moveExercise(0, 2);
    expect(names(), ['Dips', 'Fly', 'Bench']);

    notifier.moveExercise(2, 0);
    expect(names(), ['Bench', 'Dips', 'Fly']);
  });

  test('odebrání série přečísluje zbylé a smaže příznak rekordu', () {
    notifier.removeSet(0, 0);

    final sets = current().exercises.first.sets;
    expect(sets.map((s) => (s.id, s.setNumber)), [('b', 1), ('c', 2)]);
    expect(current().newPrSetIds, isEmpty);
  });

  test('nahrazení cviku zachová série jako plán, ale zruší odškrtnutí', () {
    notifier.replaceExercise(
      0,
      const Exercise(id: 'incline', name: 'Incline', gifUrl: 'x.gif'),
    );

    final exercise = current().exercises.first;
    expect(exercise.id, 'e1');
    expect(exercise.exerciseId, 'incline');
    expect(exercise.sets.map((s) => (s.reps, s.isCompleted)), [
      (10, false),
      (8, false),
      (6, false),
    ]);
    expect(current().newPrSetIds, isEmpty);
  });

  test('odebrání a přidání cviku', () {
    notifier
      ..removeExercise(1)
      ..addExercise(const Exercise(id: 'row', name: 'Row', gifUrl: ''));

    expect(names(), ['Bench', 'Fly', 'Row']);
    expect(current().exercises.last.sets, hasLength(1));
  });

  group('poznámky ke cvikům', () {
    test('při startu se načtou ze serveru, cvik bez poznámky má prázdnou',
        () async {
      await pumpEventQueue();

      expect(current().exercises.map((e) => e.note), ['lavice 3', '', '']);
    });

    test('úprava platí pro všechny výskyty cviku a uloží se po chvíli',
        () async {
      await pumpEventQueue();
      notifier.addExercise(
        const Exercise(id: 'bench', name: 'Bench', gifUrl: ''),
      );
      // Znovu přidaný cvik dostane svou poznámku.
      expect(current().exercises.last.note, 'lavice 3');

      notifier.setExerciseNote(0, 'lavice 4');
      final benches = current().exercises.where((e) => e.exerciseId == 'bench');
      expect(benches.map((e) => (e.note, e.noteDirty)), [
        ('lavice 4', true),
        ('lavice 4', true),
      ]);
      expect(notes.saved, isEmpty, reason: 'ukládá se až po dopsání');

      await Future<void>.delayed(const Duration(milliseconds: 900));

      expect(notes.saved, [('bench', 'lavice 4')]);
      expect(current().exercises.first.noteDirty, isFalse);
    });

    test('neuložená poznámka se odešle při ukončení tréninku', () async {
      await pumpEventQueue();
      notifier
        ..setExerciseNote(1, 'Úzký úchop')
        ..clear();
      await pumpEventQueue();

      expect(notes.saved, [('dips', 'Úzký úchop')]);
    });
  });

  test('zahození tréninku smaže stav i koncept, poznámky ke cvikům uloží',
      () async {
    await pumpEventQueue();
    notifier.setExerciseNote(1, 'Úzký úchop');
    await notifier.discard();
    await pumpEventQueue();

    expect(container.read(activeWorkoutProvider), isNull);
    verify(() => repo.clearDraft()).called(1);
    expect(notes.saved, [('dips', 'Úzký úchop')]);
  });

  test('koncept, který se ukládal během zahození, se smaže až po něm',
      () async {
    final order = <String>[];
    when(() => repo.saveDraft(any())).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      order.add('save');
    });
    when(() => repo.clearDraft()).thenAnswer((_) async => order.add('clear'));

    notifier.addSet(0);
    await pumpEventQueue();
    await notifier.discard();

    expect(order, ['save', 'clear']);
  });

  test('rekord padne v tréninku na cvik jen jednou', () async {
    final prRepo = _MockWorkoutRepository();
    when(() => prRepo.saveDraft(any())).thenAnswer((_) async {});
    // Cvik ještě nikdy necvičený — bez rekordu v databázi.
    when(() => prRepo.getPersonalRecord(any(), any()))
        .thenAnswer((_) async => null);
    final prContainer = ProviderContainer(
      overrides: [
        workoutRepositoryProvider.overrideWith((ref) async => prRepo),
        exerciseNoteRepositoryProvider.overrideWithValue(notes),
        currentUserProvider.overrideWithValue(const AppUser(id: 'u1')),
      ],
    );
    addTearDown(prContainer.dispose);
    final pr = prContainer.read(activeWorkoutProvider.notifier)
      ..init(
        ActiveWorkoutState(
          sessionId: 's2',
          routineId: 'r2',
          routineName: 'Push',
          startedAt: DateTime.now(),
          exercises: const [
            ActiveExercise(
              id: 'e1',
              exerciseId: 'bench',
              exerciseName: 'Bench',
              sets: [
                ActiveSet(id: 'x', setNumber: 1, reps: 10, weight: 60),
                ActiveSet(id: 'y', setNumber: 2, reps: 8, weight: 70),
                ActiveSet(id: 'z', setNumber: 3, reps: 8, weight: 65),
              ],
            ),
          ],
        ),
      );
    ActiveWorkoutState state() => prContainer.read(activeWorkoutProvider)!;

    await pr.completeSet(exerciseIndex: 0, setIndex: 0);
    expect(state().newPrSetIds, {'x'});

    // Těžší série rekord přebírá, předchozí už rekordem není.
    await pr.completeSet(exerciseIndex: 0, setIndex: 1);
    expect(state().newPrSetIds, {'y'});
    expect(state().exercises.first.sets.first.isNewPr, isFalse);

    // Slabší série rekordem není.
    await pr.completeSet(exerciseIndex: 0, setIndex: 2);
    expect(state().newPrSetIds, {'y'});

    // Snížení váhy rekordní série: rekord přejde na nejlepší jinou sérii.
    pr.updateSet(exerciseIndex: 0, setIndex: 1, weight: 50);
    await pr.recheckRecord('bench');
    expect(state().newPrSetIds, {'z'});
    expect(state().exercises.first.sets[1].isNewPr, isFalse);
    expect(state().exercises.first.sets[2].isNewPr, isTrue);
    pr.clear();
  });

  test('vymazaná váha udělá ze série sérii bez zátěže', () {
    notifier.updateSet(exerciseIndex: 0, setIndex: 1, weight: 40);
    expect(
      container.read(activeWorkoutProvider)!.exercises.first.sets[1].weight,
      40,
    );
    notifier.updateSet(exerciseIndex: 0, setIndex: 1, clearWeight: true);
    expect(
      container.read(activeWorkoutProvider)!.exercises.first.sets[1].weight,
      isNull,
    );
  });
}

class _FakeNoteRepository implements ExerciseNoteRepository {
  final saved = <(String, String)>[];

  @override
  Future<Map<String, String>> getNotes() async => {'bench': 'lavice 3'};

  @override
  Future<void> saveNote(String exerciseId, String note) async {
    saved.add((exerciseId, note));
  }
}
