import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/utils/czech_plural.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/presentation/providers/active_workout_provider.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';

class WorkoutBottomDock extends ConsumerWidget {
  const WorkoutBottomDock({required this.onFinish, super.key});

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
    final next = nextIncompleteSet(exercises);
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

    final sec = rest.secondsLeft % 60;

    return Semantics(
      label: 'Pauza, zbývá '
          '${czechPlural(m, 'minuta', 'minuty', 'minut')} '
          '${czechPlural(sec, 'sekunda', 'sekundy', 'sekund')}',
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
