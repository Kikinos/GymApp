import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/utils/calendar_grid.dart';
import 'package:gym_log/core/utils/one_rep_max.dart';
import 'package:gym_log/core/utils/weight_formatter.dart';
import 'package:gym_log/domain/entities/exercise.dart';
import 'package:gym_log/domain/entities/exercise_progress.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/domain/repositories/exercise_note_repository.dart';
import 'package:gym_log/presentation/providers/active_workout_provider.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/providers/exercise_note_provider.dart';
import 'package:gym_log/presentation/providers/exercise_provider.dart';
import 'package:gym_log/presentation/providers/history_provider.dart';
import 'package:gym_log/presentation/providers/routine_provider.dart';
import 'package:gym_log/presentation/providers/settings_provider.dart';
import 'package:gym_log/presentation/widgets/error_view.dart';
import 'package:gym_log/presentation/widgets/exercise_labels.dart';
import 'package:gym_log/presentation/widgets/exercise_note_field.dart';
import 'package:gym_log/presentation/widgets/exercise_thumbnail.dart';
import 'package:gym_log/presentation/widgets/history_calendar.dart';
import 'package:gym_log/presentation/widgets/progress_chart.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:uuid/uuid.dart';

/// Detail cviku se záložkami „O cviku" (návod z katalogu) a „Historie"
/// (série uživatele z uložených tréninků).
class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({required this.exerciseId, super.key});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(
      exerciseDetailProvider(exerciseId).select((e) => e.valueOrNull?.name),
    );

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            name ?? AppStrings.exerciseDetail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          bottom: const TabBar(
            tabs: [
              Tab(text: AppStrings.exerciseAbout),
              Tab(text: AppStrings.exerciseHistory),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _AboutTab(exerciseId: exerciseId),
            _HistoryTab(exerciseId: exerciseId),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// O cviku
// ---------------------------------------------------------------------------

class _AboutTab extends ConsumerWidget {
  const _AboutTab({required this.exerciseId});

  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercise = ref.watch(exerciseDetailProvider(exerciseId));
    final theme = Theme.of(context);

    return exercise.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => ErrorView(
        error: e,
        stackTrace: st,
        onRetry: () => ref.invalidate(exerciseDetailProvider(exerciseId)),
      ),
      data: (ex) {
        if (ex == null) {
          return const Center(child: Text('Cvik nenalezen.'));
        }
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Hero(
              tag: 'exercise_${ex.id}',
              child: ExerciseThumbnail(
                gifUrl: ex.gifUrl,
                height: 260,
                // GIF je čtvercový — celý, na bílé kartě přes celou šířku.
                fit: BoxFit.contain,
                borderRadius: BorderRadius.circular(20),
                iconSize: 48,
              ),
            ),
            const SizedBox(height: 20),
            Text(ex.name, style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            _NoteSection(exerciseId: ex.id),
            const SizedBox(height: 18),
            _LabelGroup(
              title: AppStrings.bodyPart,
              values: ex.bodyParts.map(bodyPartLabel),
            ),
            _LabelGroup(
              title: AppStrings.targetMuscles,
              values: ex.targetMuscles.map(muscleLabel),
              highlighted: true,
            ),
            _LabelGroup(
              title: AppStrings.secondaryMuscles,
              values: ex.secondaryMuscles.map(muscleLabel),
            ),
            _LabelGroup(
              title: AppStrings.equipment,
              values: ex.equipments.map(equipmentLabel),
            ),
            if (ex.instructions.isNotEmpty) ...[
              const SizedBox(height: 8),
              const SectionHeader(title: AppStrings.instructions),
              for (final (i, step) in ex.instructions.indexed)
                _InstructionStep(number: i + 1, text: _stripStepPrefix(step)),
            ],
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () => _showAddToRoutine(context, ref, ex),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text(AppStrings.addToRoutine),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              AppStrings.exerciseAttribution,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        );
      },
    );
  }

  /// ExerciseDB uvádí kroky jako „Step:1 Lie on…"; číslo kreslíme samy.
  static String _stripStepPrefix(String step) =>
      step.replaceFirst(RegExp(r'^\s*Step\s*:?\s*\d+\s*[:.)-]?\s*'), '');

  Future<void> _showAddToRoutine(
    BuildContext context,
    WidgetRef ref,
    Exercise exercise,
  ) async {
    final List<Routine> list;
    try {
      // Rutiny čekající na smazání (snackbar „Zpět“) se nenabízí.
      final hiddenIds = ref.read(hiddenRoutineIdsProvider);
      list = (await ref.read(routinesProvider.future))
          .where((r) => !hiddenIds.contains(r.id))
          .toList();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorView.messageFor(e))),
        );
      }
      return;
    }
    if (!context.mounted) return;

    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.createRoutineFirst)),
      );
      return;
    }

    final selected = await showModalBottomSheet<Routine>(
      context: context,
      builder: (ctx) => SafeArea(
        // ListView: s mnoha rutinami se seznam posouvá, místo aby přetekl.
        child: ListView(
          shrinkWrap: true,
          children: list
              .map(
                (r) => ListTile(
                  title: Text(r.name),
                  onTap: () => Navigator.pop(ctx, r),
                ),
              )
              .toList(),
        ),
      ),
    );

    if (selected == null) return;

    // ID musí být UUID — sloupec routine_exercises.id ho vyžaduje.
    const uuid = Uuid();
    final updatedExercises = [
      ...selected.exercises,
      RoutineExercise(
        id: uuid.v4(),
        exerciseId: exercise.id,
        exerciseName: exercise.name,
        exerciseGifUrl: exercise.gifUrl,
        orderIndex: selected.exercises.length,
        sets: [RoutineSetPlan(id: uuid.v4())],
      ),
    ];

    try {
      final repo = await ref.read(routineRepositoryProvider.future);
      await repo.updateRoutine(
        selected.copyWith(
          exercises: updatedExercises,
          updatedAt: DateTime.now(),
        ),
      );
      ref
        ..invalidate(routinesProvider)
        ..invalidate(routineByIdProvider(selected.id));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorView.messageFor(e))),
        );
      }
      return;
    }

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Přidáno do rutiny ${selected.name}')),
      );
    }
  }
}

/// Poznámka uživatele ke cviku — stejná jako pod cvikem v tréninku.
///
/// Ukládá se chvíli po dopsání; při odchodu z obrazovky hned.
class _NoteSection extends ConsumerStatefulWidget {
  const _NoteSection({required this.exerciseId});

  final String exerciseId;

  @override
  ConsumerState<_NoteSection> createState() => _NoteSectionState();
}

class _NoteSectionState extends ConsumerState<_NoteSection> {
  Timer? _saveTimer;
  String? _pending;

  // Načtené předem: ukládá se i z dispose(), kdy už ref použít nejde.
  late final ExerciseNoteRepository _repo;
  late final ActiveWorkoutNotifier _workout;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(exerciseNoteRepositoryProvider);
    _workout = ref.read(activeWorkoutProvider.notifier);
  }

  void _onChanged(String text) {
    _pending = text;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), _save);
  }

  Future<void> _save() async {
    final text = _pending;
    if (text == null) return;
    _pending = null;
    _saveTimer?.cancel();
    try {
      await _repo.saveNote(widget.exerciseId, text);
      if (_workout.mounted) {
        _workout.applySavedNote(widget.exerciseId, text.trim());
      }
      if (mounted) ref.invalidate(exerciseNotesProvider);
    } catch (e, st) {
      developer.log('saving exercise note failed', error: e, stackTrace: st);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorView.messageFor(e))),
        );
      }
    }
  }

  @override
  void dispose() {
    // Rozepsaná poznámka se uloží i při odchodu z obrazovky.
    if (_pending != null) unawaited(_save());
    _saveTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final notes = ref.watch(exerciseNotesProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppStrings.exerciseNote.toUpperCase(),
          style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2),
        ),
        const SizedBox(height: 6),
        ExerciseNoteField(
          note: notes.valueOrNull?[widget.exerciseId] ?? '',
          onChanged: _onChanged,
        ),
        const SizedBox(height: 4),
        Text(AppStrings.exerciseNoteInfo, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

/// Nadpis a štítky (partie, svaly, vybavení). Prázdná skupina se nekreslí.
class _LabelGroup extends StatelessWidget {
  const _LabelGroup({
    required this.title,
    required this.values,
    this.highlighted = false,
  });

  final String title;
  final Iterable<String> values;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final labels = values.toSet().toList();
    if (labels.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.2),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final label in labels)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: highlighted
                        ? AppColors.primary
                            .withValues(alpha: isDark ? 0.14 : 0.35)
                        : (isDark
                            ? AppColors.surfaceVariant
                            : AppColors.lightSurfaceVariant),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: highlighted
                          ? (isDark
                              ? AppColors.primary
                              : AppColors.accentInkStrong)
                          : null,
                      fontWeight: highlighted ? FontWeight.w600 : null,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InstructionStep extends StatelessWidget {
  const _InstructionStep({required this.number, required this.text});

  final int number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$number.',
              style: theme.textTheme.titleSmall?.copyWith(
                color: AppColors.readableAccent(isDark),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Historie
// ---------------------------------------------------------------------------

class _HistoryTab extends ConsumerStatefulWidget {
  const _HistoryTab({required this.exerciseId});

  final String exerciseId;

  @override
  ConsumerState<_HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends ConsumerState<_HistoryTab>
    with AutomaticKeepAliveClientMixin {
  /// Měsíc zvolený v kalendáři; do té doby měsíc posledního tréninku
  /// s tímto cvikem.
  DateTime? _month;

  /// Zvolený měsíc přežije přepnutí na záložku „O cviku“ a zpět.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final exerciseId = widget.exerciseId;
    // Graf načítá posledních 100 tréninků od nejnovějšího — z nich se
    // pozná, jestli cvik vůbec má historii a kdy byl naposledy.
    final progress = ref.watch(exerciseProgressProvider(exerciseId));
    final useLbs = ref.watch(settingsProvider).value?.useLbs ?? false;
    final latest = progress.valueOrNull?.firstOrNull;

    if (_month == null && latest == null) {
      if (progress.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      if (progress.hasError) {
        return ErrorView(
          error: progress.error,
          onRetry: () => ref.invalidate(exerciseProgressProvider(exerciseId)),
        );
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.history,
                size: 36,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              const Text(
                AppStrings.noExerciseHistory,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final month =
        _month ?? monthOf(latest?.startedAt.toLocal() ?? DateTime.now());
    final key = (exerciseId: exerciseId, month: month);
    final async = ref.watch(exerciseHistoryMonthProvider(key));
    final entries = async.valueOrNull ?? const <ExerciseHistoryEntry>[];
    // Cvik může být v jednom tréninku víckrát — kalendář počítá tréninky.
    final sessionStarts = {for (final e in entries) e.sessionId: e.startedAt};
    final counts = countByDay(sessionStarts.values, (d) => d);

    // Kořenová trasa: detail cviku nemusí ležet ve spodní liště.
    void openSession(String sessionId) => context.push('/session/$sessionId');

    void openDay(DateTime day) {
      final ofDay = [
        for (final e in entries)
          if (dayOf(e.startedAt.toLocal()) == day) e,
      ];
      if (ofDay.isEmpty) return;
      // Cvik může být v jednom tréninku víckrát — rozhoduje počet tréninků.
      final sessionIds = {for (final e in ofDay) e.sessionId};
      if (sessionIds.length == 1) {
        openSession(sessionIds.single);
        return;
      }
      _showDaySheet(day, ofDay, useLbs: useLbs, onOpen: openSession);
    }

    final Widget content;
    if (async.hasError && entries.isEmpty) {
      content = ErrorView(
        error: async.error,
        compact: true,
        onRetry: () => ref.invalidate(exerciseHistoryMonthProvider(key)),
      );
    } else if (async.isLoading && entries.isEmpty) {
      content = const SizedBox.shrink();
    } else if (entries.isEmpty) {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          AppStrings.monthNoWorkouts,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final e in entries)
            _HistoryCard(
              entry: e,
              useLbs: useLbs,
              onTap: () => openSession(e.sessionId),
            ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(exerciseProgressProvider(exerciseId))
          ..invalidate(exerciseHistoryMonthProvider(key));
        await ref.read(exerciseHistoryMonthProvider(key).future);
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          _ProgressSection(exerciseId: exerciseId, useLbs: useLbs),
          HistoryCalendar(
            month: month,
            counts: counts,
            loading: async.isLoading,
            onMonthChanged: (m) => setState(() => _month = m),
            onDayTap: openDay,
          ),
          const SizedBox(height: 18),
          const SectionHeader(title: AppStrings.workoutsInMonth),
          content,
        ],
      ),
    );
  }

  /// Víc tréninků s cvikem v jednom dni: série všech v dolním panelu.
  void _showDaySheet(
    DateTime day,
    List<ExerciseHistoryEntry> entries, {
    required bool useLbs,
    required ValueChanged<String> onOpen,
  }) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.75,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              Text(
                '${AppStrings.workoutsOnDay} '
                '${DateFormat('d. M. yyyy', 'cs').format(day)}',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 14),
              for (final e in entries)
                _HistoryCard(
                  entry: e,
                  useLbs: useLbs,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    onOpen(e.sessionId);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Graf progrese cviku s volbou metriky (1RM, váha, objem; u cviků
/// s vlastní vahou opakování) a změnou od prvního tréninku.
class _ProgressSection extends ConsumerStatefulWidget {
  const _ProgressSection({required this.exerciseId, required this.useLbs});

  final String exerciseId;
  final bool useLbs;

  @override
  ConsumerState<_ProgressSection> createState() => _ProgressSectionState();
}

class _ProgressSectionState extends ConsumerState<_ProgressSection> {
  ProgressMetric _metric = ProgressMetric.oneRepMax;

  String _format(double value, ProgressMetric metric) {
    if (metric == ProgressMetric.maxReps) return '${value.round()} opak.';
    if (metric == ProgressMetric.volume) {
      return formatVolumeValue(value, useLbs: widget.useLbs);
    }
    final unit = widget.useLbs ? 'lbs' : 'kg';
    final text = value.toStringAsFixed(value % 1 == 0 ? 0 : 1);
    return '${text.replaceAll('.', ',')} $unit';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final history = ref.watch(exerciseProgressProvider(widget.exerciseId));

    final entries = history.valueOrNull;
    if (entries == null || entries.isEmpty) {
      // Načítání i chybu řeší seznam pod grafem — graf se jen nezobrazí.
      return const SizedBox.shrink();
    }

    final hasWeights = historyHasWeights(entries);
    final metric = hasWeights
        ? (_metric == ProgressMetric.maxReps
            ? ProgressMetric.oneRepMax
            : _metric)
        : ProgressMetric.maxReps;
    final convert = widget.useLbs && metric != ProgressMetric.maxReps;
    final points = [
      for (final p in exerciseProgress(entries, metric))
        ProgressPoint(
          date: p.date,
          value: convert ? kgToLbs(p.value) : p.value,
        ),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    AppStrings.progress.toUpperCase(),
                    style: theme.textTheme.labelSmall
                        ?.copyWith(letterSpacing: 1.2),
                  ),
                ),
                if (points.length >= 2)
                  _ChangeLabel(
                    change: points.last.value - points.first.value,
                    format: (v) => _format(v, metric),
                  ),
              ],
            ),
            if (hasWeights) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                children: [
                  for (final (m, label) in const [
                    (ProgressMetric.oneRepMax, AppStrings.progressOneRm),
                    (ProgressMetric.maxWeight, AppStrings.progressWeight),
                    (ProgressMetric.volume, AppStrings.progressVolume),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: metric == m,
                      showCheckmark: false,
                      selectedColor: AppColors.primary
                          .withValues(alpha: isDark ? 0.2 : 0.45),
                      onSelected: (_) => setState(() => _metric = m),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            if (points.length >= 2)
              ProgressChart(
                points: points,
                formatValue: (v) => _format(v, metric),
              )
            else
              Text(
                AppStrings.progressNeedsMore,
                style: theme.textTheme.bodyMedium,
              ),
          ],
        ),
      ),
    );
  }
}

/// „+7,5 kg od prvního tréninku“ — zeleně růst, jinak neutrálně.
class _ChangeLabel extends StatelessWidget {
  const _ChangeLabel({required this.change, required this.format});

  final double change;
  final String Function(double value) format;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final rounded = (change * 10).round() / 10;
    final sign = rounded > 0 ? '+' : (rounded < 0 ? '−' : '±');
    return Tooltip(
      message: AppStrings.progressSinceFirst,
      child: Text(
        '$sign${format(rounded.abs())}',
        style: theme.textTheme.bodySmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: rounded > 0 ? AppColors.readableAccent(isDark) : null,
        ),
      ),
    );
  }
}

/// Jeden trénink v historii cviku: rutina, datum, poznámka, série a 1RM.
class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.entry,
    required this.useLbs,
    required this.onTap,
  });

  final ExerciseHistoryEntry entry;
  final bool useLbs;

  /// Otevře detail tréninku.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dim = isDark ? AppColors.dim : AppColors.lightDim;
    final exercise = entry.exercise;
    final best = exercise.bestEstimated1rm;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.routineName,
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        DateFormat('d. M. yyyy · HH:mm')
                            .format(entry.startedAt.toLocal()),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (best != null)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        AppStrings.estimated1rm.toUpperCase(),
                        style: theme.textTheme.labelSmall
                            ?.copyWith(fontSize: 10, letterSpacing: 1.1),
                      ),
                      Text(
                        formatWeight(best, useLbs: useLbs),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: AppColors.readableAccent(isDark),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            if (exercise.sets.isNotEmpty) ...[
              const SizedBox(height: 10),
              Divider(
                height: 1,
                color: isDark ? AppColors.outline : AppColors.lightOutline,
              ),
              const SizedBox(height: 8),
              for (final set in exercise.sets)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 28,
                        child: Text(
                          '${set.setNumber}.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: dim,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _setText(set),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (estimatedOneRepMax(set.weight, set.reps)
                          case final e1rm?)
                        Text(
                          '1RM ${formatWeight(e1rm, useLbs: useLbs)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: dim,
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _setText(LoggedSet set) => set.weight == null
      ? '${set.reps} opak.'
      : '${formatWeight(set.weight, useLbs: useLbs)} × ${set.reps}';
}
