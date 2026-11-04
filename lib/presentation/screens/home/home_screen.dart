import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/utils/weight_formatter.dart';
import '../../../domain/entities/workout_session.dart';
import '../../providers/active_workout_provider.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/history_provider.dart';
import '../../providers/routine_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/error_view.dart';
import '../../widgets/section_header.dart';

/// Domovská obrazovka: pozdrav, týdenní cíl, statistiky, poslední trénink
/// a rekordy.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// Kolik tréninků týdně považujeme za splněný cíl.
  static const weeklyGoal = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final lastWorkout = ref.watch(lastWorkoutProvider);
    final weekWorkouts = ref.watch(workoutsThisWeekProvider);
    final records = ref.watch(personalRecordsProvider);
    final useLbs = ref.watch(settingsProvider).value?.useLbs ?? false;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref
              ..invalidate(profileProvider)
              ..invalidate(lastWorkoutProvider)
              ..invalidate(workoutsThisWeekProvider)
              ..invalidate(personalRecordsProvider);
            await ref.read(lastWorkoutProvider.future);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
            children: [
              _Greeting(username: profile.value?.username),
              const SizedBox(height: 20),
              weekWorkouts.when(
                data: (workouts) => _WeeklyGoalCard(
                  done: workouts.length,
                  goal: weeklyGoal,
                ),
                loading: () => const _Placeholder(height: 104),
                error: (e, st) => _ErrorCard(
                  error: e,
                  stackTrace: st,
                  onRetry: () => ref.invalidate(workoutsThisWeekProvider),
                ),
              ),
              const SizedBox(height: 14),
              _WeekStats(
                workouts: weekWorkouts.value ?? const [],
                records: records.value ?? const [],
              ),
              const SizedBox(height: 22),
              const SectionHeader(title: AppStrings.lastWorkout),
              lastWorkout.when(
                data: (w) => w == null
                    ? const _NoWorkoutCard()
                    : _LastWorkoutCard(workout: w),
                loading: () => const _Placeholder(height: 128),
                error: (e, st) => _ErrorCard(
                  error: e,
                  stackTrace: st,
                  onRetry: () => ref.invalidate(lastWorkoutProvider),
                ),
              ),
              const SizedBox(height: 22),
              const SectionHeader(title: AppStrings.records),
              records.when(
                data: (prs) => prs.isEmpty
                    ? AppCard(
                        child: Text(
                          AppStrings.noRecordsYet,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      )
                    : _RecordsGrid(records: prs, useLbs: useLbs),
                loading: () => const _Placeholder(height: 80),
                error: (e, st) => _ErrorCard(
                  error: e,
                  stackTrace: st,
                  onRetry: () => ref.invalidate(personalRecordsProvider),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// „PONDĚLÍ 6. 7. / Čau, marek." a kolečko s iniciálou.
class _Greeting extends StatelessWidget {
  const _Greeting({required this.username});

  final String? username;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final name = (username == null || username!.isEmpty) ? '' : username!;
    final date = DateFormat('EEEE d. M.', 'cs').format(DateTime.now());

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                date.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 2.8),
              ),
              const SizedBox(height: 8),
              DotTitle(
                name.isEmpty ? AppStrings.hello : '${AppStrings.hello},\n$name',
                fontSize: 38,
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Semantics(
          button: true,
          label: AppStrings.profile,
          child: InkWell(
            onTap: () => context.go('/profile'),
            customBorder: const CircleBorder(),
            child: Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isDark
                    ? AppColors.surfaceVariant
                    : AppColors.lightSurfaceVariant,
                border: Border.all(
                  color: isDark ? AppColors.outline : AppColors.lightOutline,
                ),
              ),
              child: Text(
                name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: AppColors.readableAccent(isDark),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Karta týdenního cíle s kruhovým ukazatelem.
class _WeeklyGoalCard extends StatelessWidget {
  const _WeeklyGoalCard({required this.done, required this.goal});

  final int done;
  final int goal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final remaining = goal - done;
    final subtitle = remaining <= 0
        ? AppStrings.weeklyGoalDone
        : 'Ještě $remaining ${_workoutsWord(remaining)} do splnění.';

    return AppCard(
      child: Row(
        children: [
          _ProgressRing(value: done, max: goal),
          const SizedBox(width: 18),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.weeklyGoal, style: theme.textTheme.titleMedium),
                const SizedBox(height: 5),
                Text(subtitle, style: theme.textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// České skloňování: 1 trénink, 2–4 tréninky, 5+ tréninků.
  static String _workoutsWord(int n) {
    if (n == 1) return 'trénink';
    if (n >= 2 && n <= 4) return 'tréninky';
    return 'tréninků';
  }
}

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.value, required this.max});

  final int value;
  final int max;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final progress = max == 0 ? 0.0 : math.min(value / max, 1).toDouble();

    return Semantics(
      label: 'Splněno $value z $max tréninků',
      excludeSemantics: true,
      child: SizedBox(
        width: 68,
        height: 68,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 7,
                strokeCap: StrokeCap.round,
                color: isDark ? AppColors.primary : AppColors.accentInk,
                backgroundColor:
                    isDark ? AppColors.outline : AppColors.lightOutline,
              ),
            ),
            Text.rich(
              TextSpan(
                text: '$value',
                style: theme.textTheme.titleLarge?.copyWith(fontSize: 19),
                children: [
                  TextSpan(
                    text: '/$max',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tři čísla vedle sebe: série, čas a rekordy za tento týden.
class _WeekStats extends StatelessWidget {
  const _WeekStats({required this.workouts, required this.records});

  final List<WorkoutSession> workouts;
  final List<PersonalRecord> records;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sets = workouts.fold<int>(0, (sum, w) => sum + w.setCount);
    final seconds =
        workouts.fold<int>(0, (sum, w) => sum + (w.durationSeconds ?? 0));
    final now = DateTime.now();
    final weekStart = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    final prs = records.where((r) => !r.achievedAt.isBefore(weekStart)).length;

    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final divider = BorderSide(
      color: isDark ? AppColors.outline : AppColors.lightOutline,
    );

    return AppCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: _Stat(value: '$sets', label: AppStrings.statSets)),
            DecoratedBox(
              decoration: BoxDecoration(border: Border(left: divider)),
              child: const SizedBox(width: 0),
            ),
            Expanded(
              child: _Stat(
                value: '$hours:${minutes.toString().padLeft(2, '0')}',
                unit: 'h',
                label: AppStrings.statTime,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(border: Border(left: divider)),
              child: const SizedBox(width: 0),
            ),
            Expanded(
              child: _Stat(
                value: '$prs',
                label: AppStrings.statPr,
                highlighted: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    this.unit,
    this.highlighted = false,
  });

  final String value;
  final String label;
  final String? unit;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 16, 10, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: value,
              children: [
                if (unit != null)
                  TextSpan(
                    text: unit,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 14),
                  ),
              ],
            ),
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 24,
              letterSpacing: -0.5,
              color: highlighted ? AppColors.readableAccent(isDark) : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(label,
              style: theme.textTheme.labelSmall?.copyWith(fontSize: 10)),
        ],
      ),
    );
  }
}

/// Poslední trénink s tlačítky Detail a Opakovat.
class _LastWorkoutCard extends ConsumerStatefulWidget {
  const _LastWorkoutCard({required this.workout});

  final WorkoutSession workout;

  @override
  ConsumerState<_LastWorkoutCard> createState() => _LastWorkoutCardState();
}

class _LastWorkoutCardState extends ConsumerState<_LastWorkoutCard> {
  bool _starting = false;

  Future<void> _repeat() async {
    final routineId = widget.workout.routineId;
    final user = ref.read(currentUserProvider);
    if (routineId == null || user == null) return;

    setState(() => _starting = true);
    try {
      final routine = await ref.read(routineByIdProvider(routineId).future);
      if (routine == null) {
        _showMessage(AppStrings.routineNotFound);
        return;
      }
      final start = await ref.read(startWorkoutProvider.future);
      final state = await start(userId: user.id, routine: routine);
      ref.read(activeWorkoutProvider.notifier).init(state);
      if (mounted) await context.push('/workout/${state.sessionId}');
    } catch (e) {
      _showMessage(ErrorView.messageFor(e));
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final w = widget.workout;
    final date = DateFormat('EEE d. M.', 'cs').format(w.startedAt.toLocal());
    final meta = [
      date,
      formatDurationShort(w.durationSeconds ?? 0),
      if (w.setCount > 0) '${w.setCount} sérií',
    ].join(' · ');

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(w.routineName, style: theme.textTheme.titleLarge),
          const SizedBox(height: 7),
          Text(meta, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 15),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => context.push('/history/${w.id}'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.textTheme.titleMedium?.color,
                    side: BorderSide(
                      color: theme.dividerTheme.color ?? AppColors.outline,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(AppStrings.detail),
                ),
              ),
              if (w.routineId != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _starting ? null : _repeat,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      textStyle: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: _starting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : const Text(AppStrings.repeat),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _NoWorkoutCard extends StatelessWidget {
  const _NoWorkoutCard();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppStrings.noWorkoutsYet, style: theme.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(AppStrings.noWorkoutsHint, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: () => context.go('/routines'),
            child: const Text(AppStrings.routines),
          ),
        ],
      ),
    );
  }
}

/// Rekordy ve dvou sloupcích.
class _RecordsGrid extends StatelessWidget {
  const _RecordsGrid({required this.records, required this.useLbs});

  final List<PersonalRecord> records;
  final bool useLbs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.readableAccent(isDark);
    final shown = records.take(4).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final pr in shown)
              SizedBox(
                width: width,
                child: AppCard(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        pr.exerciseName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 5),
                      // Rekord je jedna série, takže váha a opakování
                      // patří k sobě (např. „100 kg × 5"). Delší text
                      // se v úzké kartě zmenší, místo aby se zalomil.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text.rich(
                          TextSpan(
                            text: pr.weight != null
                                ? '${formatWeight(pr.weight, useLbs: useLbs)}'
                                    ' × ${pr.reps ?? 1}'
                                : '${pr.reps ?? 0} opak.',
                            children: [
                              TextSpan(
                                text: ' ▲',
                                style: TextStyle(color: accent, fontSize: 14),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 20,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: SizedBox(
        height: height - 36,
        child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.error,
    required this.stackTrace,
    required this.onRetry,
  });

  final Object error;
  final StackTrace stackTrace;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 8, 8, 8),
      child: ErrorView(
        error: error,
        stackTrace: stackTrace,
        onRetry: onRetry,
        compact: true,
      ),
    );
  }
}
