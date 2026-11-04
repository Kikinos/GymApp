import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/utils/weight_formatter.dart';
import '../../../domain/entities/active_workout.dart';
import '../../providers/active_workout_provider.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/history_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/exercise_thumbnail.dart';
import '../../widgets/section_header.dart';
import 'widgets/workout_set_row.dart';
import 'widgets/workout_summary_sheet.dart';

/// Obrazovka běžícího tréninku: všechny cviky jako tabulky sérií,
/// aktuální cvik rozbalený, dole pauza a tlačítko pro další sérii.
class ActiveWorkoutScreen extends ConsumerStatefulWidget {
  const ActiveWorkoutScreen({required this.sessionId, super.key});

  final String sessionId;

  @override
  ConsumerState<ActiveWorkoutScreen> createState() =>
      _ActiveWorkoutScreenState();
}

class _ActiveWorkoutScreenState extends ConsumerState<ActiveWorkoutScreen>
    with WidgetsBindingObserver {
  bool _isFinishing = false;

  /// Cviky, které si uživatel ručně rozbalil (kromě aktuálního).
  final Set<int> _expanded = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkDraftRestore();
  }

  Future<void> _checkDraftRestore() async {
    final state = ref.read(activeWorkoutProvider);
    if (state != null) return;

    final restore = await ref.read(restoreWorkoutDraftProvider.future);
    final draft = await restore();
    if (draft == null || !mounted) return;

    final shouldRestore = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.restoreDraft),
        content: const Text(AppStrings.restoreDraftMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(AppStrings.restore),
          ),
        ],
      ),
    );

    if (shouldRestore == true) {
      ref.read(activeWorkoutProvider.notifier).restore(draft.state);
      return;
    }

    // Odmítnutý draft je potřeba zahodit, jinak se dialog objeví znovu
    // při každém dalším vstupu na obrazovku.
    final repo = await ref.read(workoutRepositoryProvider.future);
    await repo.clearDraft();
    if (mounted) context.go('/home');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.paused) {
      ref.read(activeWorkoutProvider.notifier).saveDraftNow();
    }
  }

  Future<void> _finishWorkout() async {
    // Dvojí odeslání by poslalo stejné série dvakrát.
    if (_isFinishing) return;

    final state = ref.read(activeWorkoutProvider);
    if (state == null) return;

    // null = uživatel se vrátil k tréninku, jinak poznámka (i prázdná).
    final notes = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => WorkoutSummarySheet(state: state),
    );

    if (notes == null || !mounted) return;

    final user = ref.read(currentUserProvider);
    if (user == null) {
      _showError(AppStrings.errorGeneric);
      return;
    }

    setState(() => _isFinishing = true);
    try {
      final finish = await ref.read(finishWorkoutProvider.future);
      await finish(state: state, userId: user.id, notes: notes);
    } catch (e, st) {
      developer.log('finishWorkout failed', error: e, stackTrace: st);
      // Trénink zůstává v paměti i v draftu, takže o něj uživatel nepřijde.
      if (mounted) {
        setState(() => _isFinishing = false);
        _showError(AppStrings.errorWorkoutNotSaved);
      }
      return;
    }

    ref.read(activeWorkoutProvider.notifier).clear();
    // Po dokončení jsou zastaralé všechny přehledy, nejen historie.
    ref
      ..invalidate(workoutHistoryProvider)
      ..invalidate(lastWorkoutProvider)
      ..invalidate(workoutsThisWeekProvider)
      ..invalidate(personalRecordsProvider)
      ..invalidate(personalRecordCountProvider)
      ..invalidate(profileStatsProvider);

    if (mounted) context.go('/home');
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasWorkout =
        ref.watch(activeWorkoutProvider.select((s) => s != null));

    // Stav je prázdný, když trénink neběží — například když uživatel odmítl
    // obnovit draft. Bez cesty ven by tu zůstal viset nekonečný spinner.
    if (!hasWorkout) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: AppStrings.back,
            onPressed: () => context.go('/home'),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  AppStrings.noActiveWorkout,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => context.go('/home'),
                  child: const Text(AppStrings.backHome),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return PopScope(
      // Odchod trénink neukončí — běží dál a vrátit se k němu jde lištou
      // nad spodní navigací. Draft se uloží hned, ne až za 30 s.
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) ref.read(activeWorkoutProvider.notifier).saveDraftNow();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Header(
                    isFinishing: _isFinishing,
                    onFinish: _finishWorkout,
                  ),
                  Expanded(
                    child: _ExerciseList(
                      expanded: _expanded,
                      onToggleExpanded: (i) => setState(() {
                        _expanded.contains(i)
                            ? _expanded.remove(i)
                            : _expanded.add(i);
                      }),
                    ),
                  ),
                  _BottomDock(
                    onFinish: _isFinishing ? null : _finishWorkout,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// První nedokončená série v pořadí tréninku. `null` = vše odcvičeno.
({int exercise, int set})? _nextSet(List<ActiveExercise> exercises) {
  for (var e = 0; e < exercises.length; e++) {
    final sets = exercises[e].sets;
    for (var s = 0; s < sets.length; s++) {
      if (!sets[s].isCompleted) return (exercise: e, set: s);
    }
  }
  return null;
}

/// Zpět · název rutiny a velký čas · Ukončit.
///
/// Sleduje jen čas a název — překresluje se každou sekundu, zbytek ne.
class _Header extends ConsumerWidget {
  const _Header({required this.isFinishing, required this.onFinish});

  final bool isFinishing;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final name =
        ref.watch(activeWorkoutProvider.select((s) => s?.routineName)) ?? '';
    final elapsed =
        ref.watch(activeWorkoutProvider.select((s) => s?.elapsedSeconds)) ?? 0;
    final danger = AppColors.dangerFor(isDark);

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 20, 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            tooltip: AppStrings.back,
            onPressed: () => context.pop(),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(fontSize: 11),
                ),
                Text(
                  formatDurationHms(elapsed),
                  style: theme.textTheme.headlineLarge?.copyWith(
                    fontSize: 30,
                    height: 1.1,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: isFinishing ? null : onFinish,
            style: OutlinedButton.styleFrom(
              foregroundColor: danger,
              side: BorderSide(color: danger.withValues(alpha: 0.45)),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              minimumSize: const Size(0, 40),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
            child: isFinishing
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: danger,
                    ),
                  )
                : const Text(AppStrings.endWorkout),
          ),
        ],
      ),
    );
  }
}

/// Seznam cviků. Neodebírá čas, takže se nepřekresluje každou sekundu.
class _ExerciseList extends ConsumerWidget {
  const _ExerciseList({
    required this.expanded,
    required this.onToggleExpanded,
  });

  final Set<int> expanded;
  final ValueChanged<int> onToggleExpanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercises =
        ref.watch(activeWorkoutProvider.select((s) => s?.exercises)) ??
            const <ActiveExercise>[];
    final prIds =
        ref.watch(activeWorkoutProvider.select((s) => s?.newPrSetIds)) ??
            const <String>{};
    final useLbs = ref.watch(settingsProvider).value?.useLbs ?? false;
    final next = _nextSet(exercises);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      children: [
        _PrBanner(exercises: exercises, prIds: prIds, useLbs: useLbs),
        for (var i = 0; i < exercises.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _ExerciseBlock(
              key: ValueKey(exercises[i].exerciseId + i.toString()),
              index: i,
              exercise: exercises[i],
              isCurrent: next?.exercise == i,
              currentSet: next?.exercise == i ? next!.set : null,
              expanded: next?.exercise == i || expanded.contains(i),
              useLbs: useLbs,
              onToggleExpanded: () => onToggleExpanded(i),
            ),
          ),
      ],
    );
  }
}

class _PrBanner extends StatelessWidget {
  const _PrBanner({
    required this.exercises,
    required this.prIds,
    required this.useLbs,
  });

  final List<ActiveExercise> exercises;
  final Set<String> prIds;
  final bool useLbs;

  @override
  Widget build(BuildContext context) {
    if (prIds.isEmpty) return const SizedBox.shrink();

    // Poslední série s rekordem v pořadí tréninku.
    String? text;
    for (final e in exercises) {
      for (final s in e.sets) {
        if (prIds.contains(s.id)) {
          final value = s.weight != null
              ? formatWeight(s.weight, useLbs: useLbs)
              : '${s.reps} opak.';
          text = '${AppStrings.newRecord} — ${e.exerciseName} $value';
        }
      }
    }
    if (text == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final ink = isDark ? AppColors.primary : AppColors.accentInkStrong;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: isDark ? 0.1 : 0.3),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark
                ? AppColors.primary.withValues(alpha: 0.35)
                : const Color(0xFFA9C94A),
          ),
        ),
        child: Row(
          children: [
            Icon(LucideIcons.trophy, size: 16, color: ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Karta cviku: hlavička s průběhem, po rozbalení tabulka sérií.
class _ExerciseBlock extends ConsumerWidget {
  const _ExerciseBlock({
    required this.index,
    required this.exercise,
    required this.isCurrent,
    required this.currentSet,
    required this.expanded,
    required this.useLbs,
    required this.onToggleExpanded,
    super.key,
  });

  final int index;
  final ActiveExercise exercise;
  final bool isCurrent;
  final int? currentSet;
  final bool expanded;
  final bool useLbs;
  final VoidCallback onToggleExpanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final notifier = ref.read(activeWorkoutProvider.notifier);
    final done = exercise.sets.where((s) => s.isCompleted).length;
    final total = exercise.sets.length;
    final allDone = total > 0 && done == total;

    final status = allDone
        ? AppStrings.exerciseDone
        : isCurrent
            ? 'Probíhá · $done z $total sérií'
            : '$done z $total sérií';

    return AppCard(
      highlighted: isCurrent,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            // Aktuální cvik je rozbalený vždy, sbalit jde jen ostatní.
            onTap: isCurrent ? null : onToggleExpanded,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
              child: Row(
                children: [
                  ExerciseThumbnail(
                    gifUrl: exercise.exerciseGifUrl ?? '',
                    width: 46,
                    height: 46,
                    animated: false,
                    borderRadius: BorderRadius.circular(13),
                    iconSize: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          exercise.exerciseName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          status,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: isCurrent || allDone
                                ? AppColors.readableAccent(isDark)
                                : null,
                            fontWeight:
                                isCurrent ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (allDone)
                    Icon(
                      Icons.check_circle,
                      color: AppColors.readableAccent(isDark),
                    )
                  else if (!isCurrent)
                    Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: theme.colorScheme.onSurface,
                    ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(
              height: 1,
              color: isDark ? AppColors.outline : AppColors.lightOutline,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 4),
              child: Column(
                children: [
                  WorkoutSetHeader(useLbs: useLbs),
                  const SizedBox(height: 6),
                  for (var s = 0; s < exercise.sets.length; s++)
                    WorkoutSetRow(
                      key: ValueKey(exercise.sets[s].id),
                      set: exercise.sets[s],
                      useLbs: useLbs,
                      isCurrent: s == currentSet,
                      onWeightChanged: (kg) => notifier.updateSet(
                        exerciseIndex: index,
                        setIndex: s,
                        weight: kg,
                      ),
                      onRepsChanged: (reps) => notifier.updateSet(
                        exerciseIndex: index,
                        setIndex: s,
                        reps: reps,
                      ),
                      onToggle: () => notifier.completeSet(
                        exerciseIndex: index,
                        setIndex: s,
                      ),
                    ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                child: TextButton.icon(
                  onPressed: () => notifier.addSet(index),
                  icon: const Icon(LucideIcons.plus, size: 16),
                  label: const Text(AppStrings.addSet),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Spodní část: pauza (když běží) a hlavní tlačítko.
class _BottomDock extends ConsumerWidget {
  const _BottomDock({required this.onFinish});

  final VoidCallback? onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final exercises =
        ref.watch(activeWorkoutProvider.select((s) => s?.exercises)) ??
            const <ActiveExercise>[];
    final rest = ref.watch(activeWorkoutProvider.select((s) => s?.restTimer));
    final notifier = ref.read(activeWorkoutProvider.notifier);
    final next = _nextSet(exercises);
    final resting = rest != null && (rest.isRunning || rest.secondsLeft > 0);

    String buttonLabel() {
      if (next == null) return AppStrings.finishWorkout.toUpperCase();
      final set = exercises[next.exercise].sets[next.set];
      return 'HOTOVÁ SÉRIE ${set.setNumber}';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.background : AppColors.lightBackground,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.outline : AppColors.lightOutline,
          ),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (resting) ...[
            _RestPanel(rest: rest),
            const SizedBox(height: 12),
          ],
          SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: next == null
                  ? onFinish
                  : () => notifier.completeSet(
                        exerciseIndex: next.exercise,
                        setIndex: next.set,
                      ),
              child: Text(buttonLabel()),
            ),
          ),
          if (next != null && !resting)
            TextButton(
              onPressed: notifier.startRestManually,
              child: const Text(AppStrings.startRest),
            ),
        ],
      ),
    );
  }
}

/// Pauza: zbývající čas, ukazatel a úpravy.
class _RestPanel extends ConsumerWidget {
  const _RestPanel({required this.rest});

  final RestTimerState rest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.readableAccent(isDark);
    final notifier = ref.read(activeWorkoutProvider.notifier);
    final total = rest.defaultDuration > rest.secondsLeft
        ? rest.defaultDuration
        : (rest.secondsLeft == 0 ? 1 : rest.secondsLeft);
    final m = rest.secondsLeft ~/ 60;
    final s = (rest.secondsLeft % 60).toString().padLeft(2, '0');

    return Semantics(
      label: 'Pauza, zbývá $m minut $s sekund',
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(AppStrings.restTimer, style: theme.textTheme.bodyMedium),
                const Spacer(),
                Text(
                  '$m:$s',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: accent,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 8),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: rest.secondsLeft / total,
                  minHeight: 5,
                  color: isDark ? AppColors.primary : AppColors.accentInk,
                ),
              ),
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () => notifier.adjustRest(-15),
                  child: const Text('−15 s'),
                ),
                TextButton(
                  onPressed: () => notifier.adjustRest(15),
                  child: const Text('+15 s'),
                ),
                const Spacer(),
                TextButton(
                  onPressed: notifier.skipRest,
                  style: TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.onSurface,
                  ),
                  child: const Text(AppStrings.skip),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
