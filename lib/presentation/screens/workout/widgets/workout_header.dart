import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/utils/duration_formatter.dart';
import 'package:gym_log/presentation/providers/active_workout_provider.dart';

/// Zpět · název rutiny a velký čas · Ukončit.
///
/// Sleduje jen čas a název — překresluje se každou sekundu, zbytek ne.
class WorkoutHeader extends ConsumerWidget {
  const WorkoutHeader({
    required this.isFinishing,
    required this.onFinish,
    super.key,
  });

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
