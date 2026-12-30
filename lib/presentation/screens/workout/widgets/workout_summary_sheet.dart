import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/utils/czech_plural.dart';
import 'package:gym_log/core/utils/duration_formatter.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/presentation/widgets/time_wheel_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Co uživatel v shrnutí zvolil při dokončení tréninku.
class WorkoutSummaryResult {
  const WorkoutSummaryResult({
    required this.notes,
    this.saveToRoutine = false,
    this.durationSeconds,
  }) : discard = false;

  /// Trénink se zahodí: neuloží se nikam, jako by nikdy neproběhl.
  const WorkoutSummaryResult.discard()
      : notes = '',
        saveToRoutine = false,
        durationSeconds = null,
        discard = true;

  /// Ručně upravená délka tréninku; null = podle stopek.
  final int? durationSeconds;

  /// Poznámka k tréninku (může být prázdná).
  final String notes;

  /// Propsat pořadí a složení cviků do rutiny.
  final bool saveToRoutine;

  /// Uživatel trénink zahodil místo dokončení.
  final bool discard;
}

/// Workout completion summary bottom sheet.
///
/// Vrací [WorkoutSummaryResult], když uživatel trénink dokončí nebo zahodí,
/// a `null`, když se vrátí zpět. Trénink bez jediné odškrtnuté série
/// dokončit nejde, jen zahodit — do historie se ukládá jen to, co se
/// opravdu odcvičilo.
class WorkoutSummarySheet extends StatefulWidget {
  const WorkoutSummarySheet({
    required this.state,
    this.offerSaveToRoutine = false,
    super.key,
  });

  final ActiveWorkoutState state;

  /// Během tréninku se změnilo pořadí nebo složení cviků oproti rutině —
  /// zeptat se, jestli změny uložit i do ní.
  final bool offerSaveToRoutine;

  @override
  State<WorkoutSummarySheet> createState() => _WorkoutSummarySheetState();
}

class _WorkoutSummarySheetState extends State<WorkoutSummarySheet> {
  final _notesController = TextEditingController();
  bool _saveToRoutine = false;

  /// Délka upravená uživatelem (zapomenuté ukončení, uložení až později
  /// kvůli chybějícímu signálu). null = podle stopek.
  int? _durationOverride;

  Future<void> _editDuration(int currentSeconds) async {
    final picked = await showTimeWheelPicker(
      context,
      initialTime: TimeOfDay(
        hour: currentSeconds ~/ 3600,
        minute: currentSeconds % 3600 ~/ 60,
      ),
      title: AppStrings.workoutDuration,
      hourCount: 13,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _durationOverride = picked.hour * 3600 + picked.minute * 60;
    });
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  /// Zahození odcvičených sérií se potvrzuje; prázdný trénink ne,
  /// v něm není o co přijít.
  Future<void> _discard({required bool confirm}) async {
    if (confirm) {
      final danger = Theme.of(context).colorScheme.error;
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text(AppStrings.discardWorkoutTitle),
          content: const Text(AppStrings.discardWorkoutBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text(AppStrings.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: danger),
              child: const Text(AppStrings.discard),
            ),
          ],
        ),
      );
      if (!(ok ?? false) || !mounted) return;
    }
    Navigator.pop(context, const WorkoutSummaryResult.discard());
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final newPrCount = state.newPrSetIds.length;
    final isEmpty = state.completedSetCount == 0;
    final danger = Theme.of(context).colorScheme.error;

    if (isEmpty) {
      return SafeArea(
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
              const SizedBox(height: 16),
              const Text(
                AppStrings.emptyWorkoutInfo,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => _discard(confirm: false),
                child: const Text(AppStrings.discardWorkout),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(AppStrings.backToWorkout),
              ),
            ],
          ),
        ),
      );
    }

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
                value: formatDurationHms(
                  _durationOverride ?? state.elapsedSeconds,
                ),
                note: _durationOverride == null
                    ? null
                    : AppStrings.durationEdited,
                onEdit: () =>
                    _editDuration(_durationOverride ?? state.elapsedSeconds),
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
              if (widget.offerSaveToRoutine) ...[
                const SizedBox(height: 12),
                SwitchListTile(
                  value: _saveToRoutine,
                  onChanged: (v) => setState(() => _saveToRoutine = v),
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${AppStrings.saveToRoutine} „${state.routineName}“',
                  ),
                  subtitle: const Text(AppStrings.saveToRoutineHint),
                ),
              ],
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.pop(
                  context,
                  WorkoutSummaryResult(
                    notes: _notesController.text.trim(),
                    saveToRoutine: widget.offerSaveToRoutine && _saveToRoutine,
                    durationSeconds: _durationOverride,
                  ),
                ),
                child: const Text(AppStrings.finishWorkout),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(AppStrings.backToWorkout),
              ),
              TextButton(
                onPressed: () => _discard(confirm: true),
                style: TextButton.styleFrom(foregroundColor: danger),
                child: const Text(AppStrings.discardWorkout),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.note,
    this.onEdit,
  });

  final String label;
  final String value;

  /// Drobný text vedle hodnoty (např. „upraveno“).
  final String? note;

  /// Hodnotu jde upravit — řádek je klikací a má ikonu tužky.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyLarge)),
          if (note != null) ...[
            Text(note!, style: theme.textTheme.bodySmall),
            const SizedBox(width: 8),
          ],
          Text(value, style: theme.textTheme.titleMedium),
          if (onEdit != null) ...[
            const SizedBox(width: 8),
            Icon(LucideIcons.pencil, size: 16, color: theme.hintColor),
          ],
        ],
      ),
    );
    if (onEdit == null) return row;
    return Tooltip(
      message: AppStrings.editWorkoutDuration,
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(8),
        child: row,
      ),
    );
  }
}
