import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/domain/entities/exercise.dart';
import 'package:gym_log/domain/repositories/exercise_repository.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/providers/exercise_provider.dart';

/// Katalog, kde se odpověď na každý dotaz pustí ručně — jde tak
/// nasimulovat, že pomalý starší dotaz doběhne až po novějším.
class _ControlledRepository implements ExerciseRepository {
  final pending = <String, Completer<ExercisePage>>{};

  @override
  Future<ExercisePage> listExercises({
    String? query,
    String? bodyPart,
    String? targetMuscle,
    String? after,
    int limit = 25,
  }) {
    final key = query ?? '';
    return (pending[key] = Completer<ExercisePage>()).future;
  }

  void answer(String query, List<String> names) {
    pending[query]!.complete(
      ExercisePage(
        exercises: [
          for (final n in names) Exercise(id: n, name: n, gifUrl: ''),
        ],
        total: names.length,
        hasNextPage: false,
      ),
    );
  }

  @override
  Future<Exercise?> getExerciseById(String id) async => null;
  @override
  Future<List<String>> getBodyPartList() async => const [];
  @override
  Future<List<String>> getMuscleList() async => const [];
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  late _ControlledRepository repo;
  late ProviderContainer container;

  setUp(() {
    repo = _ControlledRepository();
    container = ProviderContainer(
      overrides: [
        exerciseRepositoryProvider.overrideWith((ref) async => repo),
      ],
    );
  });

  tearDown(() => container.dispose());

  test('pozdní odpověď na starší hledání nepřepíše novější', () async {
    final provider = exerciseSearchProvider(ExerciseSearchScope.catalog);
    final sub = container.listen(provider, (_, __) {});
    final notifier = container.read(provider.notifier);

    unawaited(notifier.search(query: 'bench'));
    await _settle();
    unawaited(notifier.search(query: 'bench press'));
    await _settle();

    repo.answer('bench press', ['Bench press']);
    await _settle();
    repo.answer('bench', ['Bench dip', 'Bench press', 'Bench row']);
    await _settle();

    final state = container.read(provider);
    expect(state.query, 'bench press');
    expect(state.exercises.map((e) => e.name), ['Bench press']);
    expect(state.isLoading, isFalse);
    sub.close();
  });

  test('katalog a výběr cviku mají oddělený stav', () async {
    final catalog = exerciseSearchProvider(ExerciseSearchScope.catalog);
    final picker = exerciseSearchProvider(ExerciseSearchScope.picker);
    final subs = [
      container.listen(catalog, (_, __) {}),
      container.listen(picker, (_, __) {}),
    ];

    container.read(picker.notifier).selectTargetMuscle('biceps');
    await _settle();

    expect(container.read(picker).selectedTargetMuscle, 'biceps');
    expect(container.read(catalog).selectedTargetMuscle, isNull);
    for (final s in subs) {
      s.close();
    }
  });
}
