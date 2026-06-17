import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/exercise.dart';
import '../../domain/repositories/exercise_repository.dart';
import 'dependency_providers.dart';

List<Exercise> sortExercisesAlphabetically(List<Exercise> exercises) {
  final sorted = [...exercises];
  sorted.sort(
    (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
  );
  return sorted;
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

/// Exercise catalog search notifier.
class ExerciseSearchNotifier extends StateNotifier<ExerciseSearchState> {
  ExerciseSearchNotifier(this._ref) : super(const ExerciseSearchState());

  final Ref _ref;

  Future<ExercisePage> _fetchPage({String? after}) async {
    final repo = await _ref.read(exerciseRepositoryProvider.future);
    return repo.listExercises(
      query: state.query.isEmpty ? null : state.query,
      bodyPart: state.selectedBodyPart,
      targetMuscle: state.selectedTargetMuscle,
      after: after,
    );
  }

  Future<void> search({String? query, bool reset = true}) async {
    state = state.copyWith(
      query: query ?? state.query,
      isLoading: true,
      isLoadingMore: false,
      error: null,
      exercises: reset ? [] : state.exercises,
      clearCursor: reset,
    );

    try {
      final page = await _fetchPage();

      state = state.copyWith(
        exercises: sortExercisesAlphabetically(
          reset ? page.exercises : [...state.exercises, ...page.exercises],
        ),
        isLoading: false,
        hasMore: page.hasNextPage && page.exercises.isNotEmpty,
        nextCursor: page.nextCursor,
        total: page.total,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.isLoading || state.isLoadingMore) return;
    if (state.nextCursor == null) return;

    final cursor = state.nextCursor;
    state = state.copyWith(isLoadingMore: true);

    try {
      final page = await _fetchPage(after: cursor);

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
      state = state.copyWith(isLoadingMore: false, error: e.toString());
    }
  }

  void selectBodyPart(String? bodyPart) {
    state = state.copyWith(
      selectedBodyPart: bodyPart,
      clearBodyPart: bodyPart == null,
    );
    search(reset: true);
  }

  void selectTargetMuscle(String? muscle) {
    state = state.copyWith(
      selectedTargetMuscle: muscle,
      clearTargetMuscle: muscle == null,
      clearBodyPart: true,
    );
    search(reset: true);
  }
}

final exerciseSearchProvider =
    StateNotifierProvider<ExerciseSearchNotifier, ExerciseSearchState>((ref) {
  return ExerciseSearchNotifier(ref);
});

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
