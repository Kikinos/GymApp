import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/presentation/providers/exercise_provider.dart';
import 'package:gym_log/presentation/widgets/error_view.dart';
import 'package:gym_log/presentation/widgets/exercise_filter_panel.dart';
import 'package:gym_log/presentation/widgets/exercise_labels.dart';
import 'package:gym_log/presentation/widgets/exercise_thumbnail.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';
import 'package:shimmer/shimmer.dart';

/// Exercise catalog screen.
class ExercisesScreen extends ConsumerStatefulWidget {
  const ExercisesScreen({super.key});

  @override
  ConsumerState<ExercisesScreen> createState() => _ExercisesScreenState();
}

class _ExercisesScreenState extends ConsumerState<ExercisesScreen> {
  static final _search = exerciseSearchProvider(ExerciseSearchScope.catalog);

  final _scrollController = ScrollController();
  final _searchController = TextEditingController();
  final _headerKey = GlobalKey();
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
    // Hledaný text drží provider, pole ho po návratu na obrazovku ukáže.
    _searchController.text = ref.read(_search).query;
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

  void _fillShortListIfNeeded(ExerciseSearchState state) {
    if (!mounted || state.isLoading || state.isLoadingMore || !state.hasMore) {
      return;
    }
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.maxScrollExtent > 0) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(_search.notifier).loadMore();
    });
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
  /// posouvají spolu s cviky — pevně by zabraly skoro celou obrazovku.
  /// Měří se celé okno, ne prostor pro obsah: ten zmenší i klávesnice
  /// a rozložení by se při psaní přeskládalo a pole ztratilo fokus.
  static const _compactHeight = 600.0;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_search);
    _fillShortListIfNeeded(state);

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
              prefixIcon: Icon(Icons.search, size: 22),
              contentPadding: EdgeInsets.symmetric(vertical: 16),
            ),
            onChanged: _onSearchChanged,
          ),
        ),
        const ExerciseFilterPanel(scope: ExerciseSearchScope.catalog),
      ],
    );
    final attribution = Padding(
      padding: const EdgeInsets.all(8),
      child: Text(
        AppStrings.exerciseAttribution,
        style: Theme.of(context).textTheme.labelSmall,
        textAlign: TextAlign.center,
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const GymAppBar(title: AppStrings.exercises),
      body: Builder(
        builder: (context) {
          final compact = MediaQuery.sizeOf(context).height < _compactHeight;
          final scroll = CustomScrollView(
            controller: _scrollController,
            slivers: [
              if (compact) SliverToBoxAdapter(child: header),
              _buildBody(state),
              if (compact) SliverToBoxAdapter(child: attribution),
            ],
          );
          if (compact) return scroll;
          return Column(
            children: [header, Expanded(child: scroll), attribution],
          );
        },
      ),
    );
  }

  Widget _buildBody(ExerciseSearchState state) {
    if (state.isLoading && state.exercises.isEmpty) return _buildShimmerGrid();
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
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      sliver: SliverGrid.builder(
        gridDelegate: _gridDelegate,
        itemCount: state.exercises.length + (state.isLoadingMore ? 1 : 0),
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
            if (ex.equipments.isNotEmpty) equipmentLabel(ex.equipments.first),
          ].join(' · ');
          return AppCard(
            padding: EdgeInsets.zero,
            onTap: () => context.push('/exercises/${ex.id}'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ExerciseThumbnail(gifUrl: ex.gifUrl, iconSize: 44),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(13, 11, 13, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ex.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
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
    );
  }

  Widget _buildShimmerGrid() {
    return SliverPadding(
      padding: const EdgeInsets.all(16),
      sliver: SliverGrid.builder(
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
      ),
    );
  }
}
