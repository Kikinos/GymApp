import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/duration_formatter.dart';
import '../../../../domain/entities/active_workout.dart';

/// Circular rest timer with adjust and skip controls.
class RestTimerWidget extends StatelessWidget {
  const RestTimerWidget({
    required this.restTimer,
    required this.onAdjust,
    required this.onReset,
    required this.onSkip,
    super.key,
  });

  final RestTimerState restTimer;
  final ValueChanged<int> onAdjust;
  final VoidCallback onReset;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final progress = restTimer.defaultDuration > 0
        ? (restTimer.secondsLeft / restTimer.defaultDuration).clamp(0.0, 1.0)
        : 0.0;
    final muted = isDark ? AppColors.onSurface : AppColors.lightOnSurface;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              AppStrings.restTimer,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: muted,
                    letterSpacing: 0.4,
                  ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: 132,
              height: 132,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 132,
                    height: 132,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.16),
                          blurRadius: 28,
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 118,
                    height: 118,
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 8,
                      strokeCap: StrokeCap.round,
                      backgroundColor:
                          isDark ? AppColors.outline : AppColors.lightOutline,
                      valueColor:
                          const AlwaysStoppedAnimation(AppColors.primary),
                    ),
                  ),
                  Text(
                    formatDurationHms(restTimer.secondsLeft),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _TimerChip(label: '−15 s', onPressed: () => onAdjust(-15)),
                _TimerChip(
                  label: '',
                  icon: Icons.refresh_rounded,
                  onPressed: onReset,
                ),
                _TimerChip(label: '+15 s', onPressed: () => onAdjust(15)),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onSkip,
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                child: const Text('Přeskočit'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimerChip extends StatelessWidget {
  const _TimerChip({
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor:
            isDark ? AppColors.onBackground : AppColors.lightOnBackground,
        backgroundColor:
            isDark ? AppColors.surfaceVariant : AppColors.lightSurfaceVariant,
        minimumSize: const Size(44, 36),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: const StadiumBorder(),
      ),
      child: icon != null ? Icon(icon, size: 18) : Text(label),
    );
  }
}
