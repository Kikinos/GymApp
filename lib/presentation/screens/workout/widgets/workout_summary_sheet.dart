import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/duration_formatter.dart';
import '../../../../domain/entities/active_workout.dart';

/// Workout completion summary bottom sheet.
class WorkoutSummarySheet extends StatelessWidget {
  const WorkoutSummarySheet({required this.state, super.key});

  final ActiveWorkoutState state;

  @override
  Widget build(BuildContext context) {
    final newPrCount = state.newPrSetIds.length;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.workoutSummary,
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              _SummaryRow(
                label: AppStrings.totalTime,
                value: formatDurationHms(state.elapsedSeconds),
              ),
              _SummaryRow(
                label: AppStrings.totalSets,
                value: '${state.completedSetCount}',
              ),
              if (newPrCount > 0)
                _SummaryRow(
                  label: AppStrings.personalRecords,
                  value: '$newPrCount nových PR!',
                ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text(AppStrings.finishWorkout),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text(AppStrings.cancel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: Theme.of(context).textTheme.bodyLarge),
          Text(value, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}
