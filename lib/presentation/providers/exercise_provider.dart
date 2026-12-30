import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:gym_log/domain/entities/exercise.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';

List<Exercise> sortExercisesAlphabetically(List<Exercise> exercises) {
  return [...exercises]..sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
}

/// Exercise search state.
class ExerciseSearchState {
  const ExerciseSearchState({
    this.query = '',
    this.selectedBodyPart,
    this.selectedTargetMuscle,
    this.exercises = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = false,
    this.nextCursor,
    this.error,
    this.total = 0,
  });

  final String query;
  final String? selectedBodyPart;
  final String? selectedTargetMuscle;
  final List<Exercise> exercises;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final String? nextCursor;
  final String? error;
  final int total;

  ExerciseSearchState copyWith({
    String? query,
    String? selectedBodyPart,
    String? selectedTargetMuscle,
    List<Exercise>? exercises,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    String? nextCursor,
    String? error,
    int? total,
    bool clearBodyPart = false,
    bool clearTargetMuscle = false,
    bool clearCursor = false,
  }) {
    return ExerciseSearchState(
      query: query ?? this.query,
      selectedBodyPart:
          clearBodyPart ? null : (selectedBodyPart ?? this.selectedBodyPart),
      selectedTargetMuscle: clearTargetMuscle
          ? null
          : (selectedTargetMuscle ?? this.selectedTargetMuscle),
      exercises: exercises ?? this.exercises,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      nextCursor: clearCursor ? null : (nextCursor ?? this.nextCursor),
      error: error,
      total: total ?? this.total,
    );
  }
}

/// Kde se vyhledávání používá. Katalog a výběr cviku (picker) mají každý
/// svůj stav — dřív sdílely jeden, takže filtr nebo hledaný text z pickeru
/// zůstal viset v katalogu a naopak.
enum ExerciseSearchScope { catalog, picker }

/// Vyhledávání v katalogu cviků se stránkováním.
///
/// Odpovědi ze sítě mohou dorazit v jiném pořadí, než odešly dotazy
/// (pomalé „bench“ doběhne až po rychlém „bench press“). Každé hledání
/// proto dostane pořadové číslo a výsledek staršího hledání se zahodí.
class ExerciseSearchNotifier extends StateNotifier<ExerciseSearchState> {
  ExerciseSearchNotifier(this._ref) : super(const ExerciseSearchState());

  final Ref _ref;

  /// Pořadové číslo posledního hledání; starší odpovědi se ignorují.
  int _generation = 0;

  Future<ExercisePage> _fetchPage({
    required String query,
    required String? bodyPart,
    required String? targetMuscle,
    String? after,
  }) async {
    final repo = await _ref.read(exerciseRepositoryProvider.future);
    return repo.listExercises(
      query: query.isEmpty ? null : query,
      bodyPart: bodyPart,
      targetMuscle: targetMuscle,
      after: after,
    );
  }

  /// Načte první stránku pro [query] (nebo aktuální text) a filtry.
  Future<void> search({String? query}) async {
    final generation = ++_generation;
    state = state.copyWith(
      query: query ?? state.query,
      isLoading: true,
      isLoadingMore: false,
      exercises: const [],
      hasMore: false,
      clearCursor: true,
    );
    // Parametry se zachytí hned — během čekání na síť je může změnit
    // další hledání.
    final params = state;

    try {
      final page = await _fetchPage(
        query: params.query,
        bodyPart: params.selectedBodyPart,
        targetMuscle: params.selectedTargetMuscle,
      );
      if (!mounted || generation != _generation) return;

      state = state.copyWith(
        exercises: sortExercisesAlphabetically(page.exercises),
        isLoading: false,
        hasMore: page.hasNextPage && page.exercises.isNotEmpty,
        nextCursor: page.nextCursor,
        total: page.total,
      );
    } catch (e) {
      if (!mounted || generation != _generation) return;
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  /// Načte další stránku výsledků aktuálního hledání.
  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoading || state.isLoadingMore) return;
    final cursor = state.nextCursor;
    if (cursor == null) return;

    final generation = _generation;
    final params = state;
    state = state.copyWith(isLoadingMore: true);

    try {
      final page = await _fetchPage(
        query: params.query,
        bodyPart: params.selectedBodyPart,
        targetMuscle: params.selectedTargetMuscle,
        after: cursor,
      );
      // Mezitím začalo nové hledání — tahle stránka patří ke starému.
      if (!mounted || generation != _generation) return;

      if (page.exercises.isEmpty || page.nextCursor == cursor) {
        state = state.copyWith(isLoadingMore: false, hasMore: false);
        return;
      }

      state = state.copyWith(
        exercises: sortExercisesAlphabetically(
          [...state.exercises, ...page.exercises],
        ),
        isLoadingMore: false,
        hasMore: page.hasNextPage,
        nextCursor: page.nextCursor,
        total: page.total,
      );
    } catch (e) {
      if (!mounted || generation != _generation) return;
      state = state.copyWith(isLoadingMore: false, error: e.toString());
    }
  }

  void selectBodyPart(String? bodyPart) {
    state = state.copyWith(
      selectedBodyPart: bodyPart,
      clearBodyPart: bodyPart == null,
    );
    search();
  }

  void selectTargetMuscle(String? muscle) {
    state = state.copyWith(
      selectedTargetMuscle: muscle,
      clearTargetMuscle: muscle == null,
      clearBodyPart: true,
    );
    search();
  }
}

/// Stav vyhledávání zvlášť pro katalog a pro výběr cviku. Po zavření
/// obrazovky se zahodí (data zůstávají v cache datového zdroje).
final exerciseSearchProvider = StateNotifierProvider.autoDispose
    .family<ExerciseSearchNotifier, ExerciseSearchState, ExerciseSearchScope>(
  (ref, scope) => ExerciseSearchNotifier(ref),
);

/// Body part list provider.
final bodyPartListProvider = FutureProvider<List<String>>((ref) async {
  final repo = await ref.watch(exerciseRepositoryProvider.future);
  return repo.getBodyPartList();
});

/// Target muscle list provider.
final muscleListProvider = FutureProvider<List<String>>((ref) async {
  final repo = await ref.watch(exerciseRepositoryProvider.future);
  return repo.getMuscleList();
});

/// Single exercise detail provider.
final exerciseDetailProvider =
    FutureProvider.family<Exercise?, String>((ref, id) async {
  final repo = await ref.watch(exerciseRepositoryProvider.future);
  return repo.getExerciseById(id);
});
