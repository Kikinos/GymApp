import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/czech_plural.dart';
import '../../../../core/utils/duration_formatter.dart';
import '../../../../domain/entities/active_workout.dart';

/// Workout completion summary bottom sheet.
///
/// Vrací poznámku k tréninku (může být prázdná), když uživatel trénink
/// dokončí, a `null`, když se vrátí zpět.
class WorkoutSummarySheet extends StatefulWidget {
  const WorkoutSummarySheet({required this.state, super.key});

  final ActiveWorkoutState state;

  @override
  State<WorkoutSummarySheet> createState() => _WorkoutSummarySheetState();
}

class _WorkoutSummarySheetState extends State<WorkoutSummarySheet> {
  final _notesController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final newPrCount = state.newPrSetIds.length;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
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
                  value: '${czechPlural(
                    newPrCount,
                    'nový rekord',
                    'nové rekordy',
                    'nových rekordů',
                  )}!',
                ),
              const SizedBox(height: 16),
              TextField(
                controller: _notesController,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                // Stejný limit hlídá databáze (workout_sessions_notes_length).
                inputFormatters: [LengthLimitingTextInputFormatter(2000)],
                decoration: const InputDecoration(
                  labelText: AppStrings.workoutNotes,
                  hintText: AppStrings.workoutNotesHint,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () =>
                    Navigator.pop(context, _notesController.text.trim()),
                child: const Text(AppStrings.finishWorkout),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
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
