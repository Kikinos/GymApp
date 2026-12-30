import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/exercise.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/presentation/providers/active_workout_provider.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/providers/history_provider.dart';
import 'package:gym_log/presentation/providers/routine_provider.dart';
import 'package:gym_log/presentation/providers/settings_provider.dart';
import 'package:gym_log/presentation/providers/tips_provider.dart';
import 'package:gym_log/presentation/screens/workout/widgets/workout_bottom_dock.dart';
import 'package:gym_log/presentation/screens/workout/widgets/workout_exercise_card.dart';
import 'package:gym_log/presentation/screens/workout/widgets/workout_header.dart';
import 'package:gym_log/presentation/screens/workout/widgets/workout_pr_banner.dart';
import 'package:gym_log/presentation/screens/workout/widgets/workout_summary_sheet.dart';
import 'package:gym_log/presentation/widgets/start_workout.dart';
import 'package:lucide_icons/lucide_icons.dart';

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

  /// ID cviků, které si uživatel ručně rozbalil (kromě aktuálního).
  /// Podle ID, ne pozice — cviky jde během tréninku přeřadit.
  final Set<String> _expanded = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkDraftRestore();
  }

  Future<void> _checkDraftRestore() async {
    // Obrazovka otevřená přímo (odkaz, obnovení stránky) bez běžícího
    // tréninku — nabídne koncept, jinak se vrátí domů.
    final restored = await offerDraftRestore(context, ref);
    if (restored == false && mounted) context.go('/home');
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

    if (ref.read(activeWorkoutProvider) == null) return;

    // Rutina kvůli otázce, jestli změny pořadí a cviků uložit i do ní.
    // Načítá se ze sítě — mezitím se na tlačítku točí kolečko.
    setState(() => _isFinishing = true);
    final routine =
        await _loadRoutine(ref.read(activeWorkoutProvider)?.routineId);
    if (!mounted) return;
    setState(() => _isFinishing = false);
    final state = ref.read(activeWorkoutProvider);
    if (state == null) return;
    final offerSaveToRoutine =
        routine != null && state.structureDiffersFrom(routine);

    // null = uživatel se vrátil k tréninku.
    final result = await showModalBottomSheet<WorkoutSummaryResult>(
      context: context,
      isScrollControlled: true,
      builder: (_) => WorkoutSummarySheet(
        state: state,
        offerSaveToRoutine: offerSaveToRoutine,
      ),
    );

    if (result == null || !mounted) return;

    if (result.discard) {
      await _discardWorkout();
      return;
    }

    final user = ref.read(currentUserProvider);
    if (user == null) {
      _showError(AppStrings.errorGeneric);
      return;
    }

    setState(() => _isFinishing = true);
    try {
      final finish = await ref.read(finishWorkoutProvider.future);
      await finish(
        state: state,
        userId: user.id,
        notes: result.notes,
        durationSeconds: result.durationSeconds,
      );
    } catch (e, st) {
      developer.log('finishWorkout failed', error: e, stackTrace: st);
      // Trénink zůstává v paměti i v draftu, takže o něj uživatel nepřijde.
      if (mounted) {
        setState(() => _isFinishing = false);
        _showError(AppStrings.errorWorkoutNotSaved);
      }
      return;
    }

    // Trénink je uložený: hned zastavit časovače a smazat koncept, aby ho
    // autosave během úpravy rutiny nezapsal znovu a aplikace ho po
    // restartu nenabídla k obnovení. (discard = clear + smazání konceptu
    // po doběhnutí rozjetého zápisu; poznámky ke cvikům se uloží.)
    try {
      await ref.read(activeWorkoutProvider.notifier).discard();
    } catch (e, st) {
      developer.log(
        'draft cleanup after finish failed',
        error: e,
        stackTrace: st,
      );
    }

    // Úprava rutiny je až druhý krok a její selhání
    // už uložený trénink neohrozí.
    if (result.saveToRoutine && routine != null) {
      try {
        final repo = await ref.read(routineRepositoryProvider.future);
        await repo.updateRoutine(state.applyStructureTo(routine));
        ref
          ..invalidate(routinesProvider)
          ..invalidate(routineByIdProvider(routine.id));
      } catch (e, st) {
        developer.log('updateRoutine failed', error: e, stackTrace: st);
        _showError(AppStrings.errorRoutineNotUpdated);
      }
    }

    ref.read(activeWorkoutProvider.notifier).clear();
    // Po dokončení jsou zastaralé všechny přehledy, nejen historie.
    ref
      ..invalidate(historyMonthProvider)
      ..invalidate(lastWorkoutProvider)
      ..invalidate(workoutsThisWeekProvider)
      ..invalidate(personalRecordsProvider)
      ..invalidate(recordCountBySessionProvider)
      ..invalidate(personalRecordCountProvider)
      ..invalidate(profileStatsProvider);

    if (mounted) context.go('/home');
  }

  /// Zahodí trénink — na server nic nejde, smaže se i koncept.
  Future<void> _discardWorkout() async {
    try {
      await ref.read(activeWorkoutProvider.notifier).discard();
    } catch (e, st) {
      // Trénink už v paměti není; nesmazaný koncept jen nabídne obnovení.
      developer.log('discard workout failed', error: e, stackTrace: st);
    }
    if (mounted) context.go('/home');
  }

  /// Rutina, ze které trénink vznikl; null, když už neexistuje nebo
  /// se nedá načíst (otázka na uložení změn se pak nezobrazí).
  Future<Routine?> _loadRoutine(String? routineId) async {
    if (routineId == null || routineId.isEmpty) return null;
    try {
      final repo = await ref.read(routineRepositoryProvider.future);
      // Pomalá síť nesmí dokončení tréninku zdržet — bez rutiny se jen
      // nezobrazí otázka na uložení změn.
      return await repo
          .getRoutineById(routineId)
          .timeout(const Duration(seconds: 5));
    } catch (e, st) {
      developer.log('getRoutineById failed', error: e, stackTrace: st);
      return null;
    }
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
                  WorkoutHeader(
                    isFinishing: _isFinishing,
                    onFinish: _finishWorkout,
                  ),
                  Expanded(
                    child: _ExerciseList(
                      expanded: _expanded,
                      onToggleExpanded: (id) => setState(() {
                        _expanded.contains(id)
                            ? _expanded.remove(id)
                            : _expanded.add(id);
                      }),
                    ),
                  ),
                  WorkoutBottomDock(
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

/// Nápověda ke gestu odebrání série. Zavře se tlačítkem nebo prvním
/// skutečným přejetím (viz WorkoutExerciseCard).
class _SwipeTip extends StatelessWidget {
  const _SwipeTip({required this.onDismiss});

  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: isDark ? 0.1 : 0.3),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: isDark ? 0.3 : 0.6),
          ),
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.moveLeft,
              size: 18,
              color: AppColors.readableAccent(isDark),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                AppStrings.swipeTip,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.textTheme.titleMedium?.color,
                ),
              ),
            ),
            TextButton(
              onPressed: onDismiss,
              child: const Text(AppStrings.gotIt),
            ),
          ],
        ),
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

  final Set<String> expanded;
  final ValueChanged<String> onToggleExpanded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exercises =
        ref.watch(activeWorkoutProvider.select((s) => s?.exercises)) ??
            const <ActiveExercise>[];
    final prIds =
        ref.watch(activeWorkoutProvider.select((s) => s?.newPrSetIds)) ??
            const <String>{};
    final useLbs = ref.watch(settingsProvider).value?.useLbs ?? false;
    final showSwipeTip =
        ref.watch(swipeTipProvider) && exercises.any((e) => e.sets.isNotEmpty);
    final next = nextIncompleteSet(exercises);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      children: [
        WorkoutPrBanner(exercises: exercises, prIds: prIds, useLbs: useLbs),
        if (showSwipeTip)
          _SwipeTip(onDismiss: ref.read(swipeTipProvider.notifier).dismiss),
        for (var i = 0; i < exercises.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: WorkoutExerciseCard(
              key: ValueKey(exercises[i].id),
              index: i,
              exerciseCount: exercises.length,
              exercise: exercises[i],
              isCurrent: next?.exercise == i,
              currentSet: next?.exercise == i ? next!.set : null,
              expanded:
                  next?.exercise == i || expanded.contains(exercises[i].id),
              useLbs: useLbs,
              onToggleExpanded: () => onToggleExpanded(exercises[i].id),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => _addExercise(context, ref),
          icon: const Icon(LucideIcons.plus, size: 18),
          label: const Text(AppStrings.addExercise),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
        ),
      ],
    );
  }

  Future<void> _addExercise(BuildContext context, WidgetRef ref) async {
    final picked = await context.push<Exercise>('/pick-exercise');
    if (picked == null) return;
    ref.read(activeWorkoutProvider.notifier).addExercise(picked);
  }
}
