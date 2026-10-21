import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../domain/entities/exercise.dart';
import '../../providers/exercise_provider.dart';
import '../../widgets/error_view.dart';
import '../../widgets/exercise_filter_panel.dart';
import '../../widgets/exercise_labels.dart';
import '../../widgets/exercise_thumbnail.dart';

/// Full-screen exercise picker with filters (returns [Exercise] via pop).
class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({super.key});

  @override
  ConsumerState<ExercisePickerScreen> createState() =>
      _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(exerciseSearchProvider.notifier).search());
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (!pos.hasContentDimensions || pos.maxScrollExtent <= 0) return;
    if (pos.pixels < pos.maxScrollExtent - 200) return;
    ref.read(exerciseSearchProvider.notifier).loadMore();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      ref.read(exerciseSearchProvider.notifier).search(query: query);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exerciseSearchProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vybrat cvik'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _searchController,
              style: Theme.of(context).textTheme.bodyLarge,
              decoration: const InputDecoration(
                hintText: AppStrings.searchExercises,
                prefixIcon: Icon(Icons.search, size: 26),
                contentPadding: EdgeInsets.symmetric(vertical: 16),
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          const ExerciseFilterPanel(),
          Expanded(
            child: state.isLoading && state.exercises.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.exercises.isEmpty
                    ? (state.error != null
                        ? ErrorView(
                            error: state.error,
                            onRetry: () => ref
                                .read(exerciseSearchProvider.notifier)
                                .search(query: state.query),
                          )
                        : const Center(child: Text(AppStrings.noExercisesFound)))
                    : ListView.separated(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: state.exercises.length +
                            (state.isLoadingMore ? 1 : 0),
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          if (index >= state.exercises.length) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: CircularProgressIndicator(),
                              ),
                            );
                          }
                          final ex = state.exercises[index];
                          return _ExercisePickTile(
                            exercise: ex,
                            onTap: () => context.pop(ex),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _ExercisePickTile extends StatelessWidget {
  const _ExercisePickTile({
    required this.exercise,
    required this.onTap,
  });

  final Exercise exercise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          decoration: BoxDecoration(
            color: isDark ? AppColors.surface : AppColors.lightSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.15),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                ExerciseThumbnail(
                  gifUrl: exercise.gifUrl,
                  width: 64,
                  height: 64,
                  borderRadius: BorderRadius.circular(12),
                  iconSize: 28,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exercise.name,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontSize: 16,
                            ),
                      ),
                      if (exercise.targetMuscles.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            muscleLabel(exercise.targetMuscles.first),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(
                  LucideIcons.plus,
                  color: AppColors.readableAccent(
                    Theme.of(context).brightness == Brightness.dark,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
