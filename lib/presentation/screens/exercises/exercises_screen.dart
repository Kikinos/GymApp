import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../providers/exercise_provider.dart';
import '../../widgets/error_view.dart';
import '../../widgets/exercise_filter_panel.dart';
import '../../widgets/exercise_labels.dart';
import '../../widgets/exercise_thumbnail.dart';
import '../../widgets/section_header.dart';

/// Exercise catalog screen.
class ExercisesScreen extends ConsumerStatefulWidget {
  const ExercisesScreen({super.key});

  @override
  ConsumerState<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends ConsumerState<ExercisesScreen> {
  final _scrollController = ScrollController();
  Timer? _debounce;

  // Šířka dlaždice je omezená, takže na desktopu a webu přibydou sloupce
  // místo dvou obřích dlaždic přes celé okno.
  static const _gridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 220,
    childAspectRatio: 0.72,
    crossAxisSpacing: 12,
    mainAxisSpacing: 12,
  );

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

  void _fillShortListIfNeeded(ExerciseSearchState state) {
    if (!mounted || state.isLoading || state.isLoadingMore || !state.hasMore) {
      return;
    }
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.maxScrollExtent > 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(exerciseSearchProvider.notifier).loadMore();
    });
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
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(exerciseSearchProvider);
    _fillShortListIfNeeded(state);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const GymAppBar(title: AppStrings.exercises),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              style: Theme.of(context).textTheme.bodyLarge,
              decoration: const InputDecoration(
                hintText: AppStrings.searchExercises,
                prefixIcon: Icon(Icons.search, size: 22),
                contentPadding: EdgeInsets.symmetric(vertical: 16),
              ),
              onChanged: _onSearchChanged,
            ),
          ),
          const ExerciseFilterPanel(),
          Expanded(
            child: state.isLoading && state.exercises.isEmpty
                ? _buildShimmerGrid()
                : state.exercises.isEmpty
                    ? (state.error != null
                        ? ErrorView(
                            error: state.error,
                            onRetry: () => ref
                                .read(exerciseSearchProvider.notifier)
                                .search(query: state.query),
                          )
                        : const Center(child: Text(AppStrings.noExercisesFound)))
                    : GridView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        gridDelegate: _gridDelegate,
                        itemCount: state.exercises.length +
                            (state.isLoadingMore ? 1 : 0),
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
                          final meta = [
                            if (ex.targetMuscles.isNotEmpty)
                              muscleLabel(ex.targetMuscles.first),
                            if (ex.equipments.isNotEmpty) ex.equipments.first,
                          ].join(' · ');
                          return AppCard(
                            padding: EdgeInsets.zero,
                            onTap: () => context.push('/exercises/${ex.id}'),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: ExerciseThumbnail(
                                    gifUrl: ex.gifUrl,
                                    fit: BoxFit.cover,
                                    iconSize: 44,
                                  ),
                                ),
                                Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(13, 11, 13, 13),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ex.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleSmall
                                            ?.copyWith(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                      ),
                                      if (meta.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          meta,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(fontSize: 11),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              AppStrings.exerciseAttribution,
              style: Theme.of(context).textTheme.labelSmall,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmerGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: _gridDelegate,
      itemCount: 4,
      itemBuilder: (context, __) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        // Barvy podle režimu — dřív byly natvrdo tmavé i ve světlém motivu.
        return Shimmer.fromColors(
          baseColor: isDark
              ? AppColors.surfaceVariant
              : AppColors.lightSurfaceVariant,
          highlightColor: isDark ? AppColors.outline : AppColors.lightSurface,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        );
      },
    );
  }
}
