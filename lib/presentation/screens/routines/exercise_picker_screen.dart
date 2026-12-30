import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/entities/exercise.dart';
import 'package:gym_log/presentation/providers/exercise_provider.dart';
import 'package:gym_log/presentation/widgets/error_view.dart';
import 'package:gym_log/presentation/widgets/exercise_filter_panel.dart';
import 'package:gym_log/presentation/widgets/exercise_labels.dart';
import 'package:gym_log/presentation/widgets/exercise_thumbnail.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Full-screen exercise picker with filters (returns [Exercise] via pop).
class ExercisePickerScreen extends ConsumerStatefulWidget {
  const ExercisePickerScreen({super.key});

  @override
  ConsumerState<ExercisePickerScreen> createState() =>
      _ExercisePickerScreenState();
}

class _ExercisePickerScreenState extends ConsumerState<ExercisePickerScreen> {
  static final _search = exerciseSearchProvider(ExerciseSearchScope.picker);

  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  final _headerKey = GlobalKey();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(_search.notifier).search());
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (!pos.hasContentDimensions || pos.maxScrollExtent <= 0) return;
    if (pos.pixels < pos.maxScrollExtent - 200) return;
    ref.read(_search.notifier).loadMore();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      ref.read(_search.notifier).search(query: query);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Pod touto výškou okna (telefon na šířku) se vyhledávání a filtry
  /// posouvají spolu se seznamem — pevně by zabraly skoro celou obrazovku.
  /// Měří se celé okno, ne prostor pro obsah: ten zmenší i klávesnice
  /// a rozložení by se při psaní přeskládalo a pole ztratilo fokus.
  static const _compactHeight = 600.0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_search);

    // GlobalKey přenese hlavičku (i rozepsaný text a fokus) při otočení
    // telefonu z pevné části do posouvané a zpět.
    final header = Column(
      key: _headerKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
        const ExerciseFilterPanel(scope: ExerciseSearchScope.picker),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Vybrat cvik'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => context.pop(),
        ),
      ),
      body: Builder(
        builder: (context) {
          final compact = MediaQuery.sizeOf(context).height < _compactHeight;
          final scroll = CustomScrollView(
            controller: _scrollController,
            slivers: [
              if (compact) SliverToBoxAdapter(child: header),
              _buildBody(state),
            ],
          );
          if (compact) return scroll;
          return Column(children: [header, Expanded(child: scroll)]);
        },
      ),
    );
  }

  Widget _buildBody(ExerciseSearchState state) {
    if (state.isLoading && state.exercises.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (state.exercises.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: state.error != null
            ? ErrorView(
                error: state.error,
                onRetry: () =>
                    ref.read(_search.notifier).search(query: state.query),
              )
            : const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(AppStrings.noExercisesFound),
                ),
              ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.all(16),
      sliver: SliverList.separated(
        itemCount: state.exercises.length + (state.isLoadingMore ? 1 : 0),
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
