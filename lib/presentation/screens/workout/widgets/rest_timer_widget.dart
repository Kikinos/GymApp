import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/duration_formatter.dart';
import '../../../../domain/entities/active_workout.dart';

/// Circular rest timer widget with controls.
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
    final progress = restTimer.defaultDuration > 0
        ? restTimer.secondsLeft / restTimer.defaultDuration
        : 0.0;

    return Container(
      padding: const EdgeInsets.all(16),
      color: AppColors.surfaceVariant,
      child: Column(
        children: [
          Text(AppStrings.restTimer, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SizedBox(
            width: 100,
            height: 100,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 6,
                  backgroundColor: AppColors.outline,
                  valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                ),
                Text(
                  formatDurationHms(restTimer.secondsLeft),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: () => onAdjust(-15),
                icon: const Text('-15s', style: TextStyle(fontSize: 12)),
              ),
              IconButton(onPressed: onReset, icon: const Icon(Icons.refresh)),
              IconButton(
                onPressed: () => onAdjust(15),
                icon: const Text('+15s', style: TextStyle(fontSize: 12)),
              ),
              TextButton(onPressed: onSkip, child: const Text('Přeskočit')),
            ],
          ),
        ],
      ),
    );
  }
}
