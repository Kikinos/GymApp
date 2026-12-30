import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/exercise.dart';
import 'package:gym_log/presentation/providers/active_workout_provider.dart';
import 'package:gym_log/presentation/providers/tips_provider.dart';
import 'package:gym_log/presentation/screens/workout/widgets/reorder_exercises_sheet.dart';
import 'package:gym_log/presentation/screens/workout/widgets/workout_set_row.dart';
import 'package:gym_log/presentation/widgets/exercise_note_field.dart';
import 'package:gym_log/presentation/widgets/exercise_thumbnail.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';
import 'package:lucide_icons/lucide_icons.dart';

enum _ExerciseAction { detail, replace, reorder, remove }

/// Karta cviku: hlavička s průběhem a menu, pole pro poznámku ke cviku,
/// po rozbalení tabulka sérií. Sérii jde odebrat přejetím doleva.
class WorkoutExerciseCard extends ConsumerWidget {
  const WorkoutExerciseCard({
    required this.index,
    required this.exerciseCount,
    required this.exercise,
    required this.isCurrent,
    required this.currentSet,
    required this.expanded,
    required this.useLbs,
    required this.onToggleExpanded,
    super.key,
  });

  final int index;
  final int exerciseCount;
  final ActiveExercise exercise;
  final bool isCurrent;
  final int? currentSet;
  final bool expanded;
  final bool useLbs;
  final VoidCallback onToggleExpanded;

  void _openDetail(BuildContext context) =>
      context.push('/exercise/${exercise.exerciseId}');

  Future<void> _onAction(
    BuildContext context,
    WidgetRef ref,
    _ExerciseAction action,
  ) async {
    final notifier = ref.read(activeWorkoutProvider.notifier);
    final hasCompleted = exercise.sets.any((s) => s.isCompleted);

    switch (action) {
      case _ExerciseAction.detail:
        _openDetail(context);
      case _ExerciseAction.replace:
        if (hasCompleted &&
            !await _confirm(
              context,
              title: '${AppStrings.replaceExercise}?',
              message: AppStrings.completedSetsWillReset,
              confirmLabel: AppStrings.replaceExercise,
            )) {
          return;
        }
        if (!context.mounted) return;
        final picked = await context.push<Exercise>('/pick-exercise');
        if (picked != null) notifier.replaceExercise(index, picked);
      case _ExerciseAction.reorder:
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => const ReorderExercisesSheet(),
        );
      case _ExerciseAction.remove:
        if (hasCompleted &&
            !await _confirm(
              context,
              title: '${AppStrings.removeExercise}?',
              message: '„${exercise.exerciseName}“ i jeho odškrtnuté série '
                  'se z tréninku odeberou.',
              confirmLabel: AppStrings.removeExercise,
              destructive: true,
            )) {
          return;
        }
        notifier.removeExercise(index);
    }
  }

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
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 0, 4),
            child: Row(
              children: [
                // Klepnutí na cvik otevře jeho detail (návod, historie).
                Expanded(
                  child: InkWell(
                    onTap: () => _openDetail(context),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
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
                                    fontWeight: isCurrent
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (allDone)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(
                      Icons.check_circle,
                      color: AppColors.readableAccent(isDark),
                    ),
                  ),
                // Aktuální cvik je rozbalený vždy, sbalit jde jen ostatní.
                if (!isCurrent)
                  IconButton(
                    onPressed: onToggleExpanded,
                    tooltip: expanded ? 'Sbalit' : 'Rozbalit',
                    icon: Icon(
                      expanded ? Icons.expand_less : Icons.expand_more,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                PopupMenuButton<_ExerciseAction>(
                  tooltip: AppStrings.exerciseOptions,
                  icon: const Icon(LucideIcons.moreVertical, size: 20),
                  onSelected: (a) => _onAction(context, ref, a),
                  itemBuilder: (_) => [
                    _menuItem(
                      _ExerciseAction.detail,
                      LucideIcons.info,
                      AppStrings.exerciseDetail,
                    ),
                    _menuItem(
                      _ExerciseAction.replace,
                      LucideIcons.repeat,
                      AppStrings.replaceExercise,
                    ),
                    if (exerciseCount > 1)
                      _menuItem(
                        _ExerciseAction.reorder,
                        LucideIcons.arrowUpDown,
                        AppStrings.reorderExercises,
                      ),
                    _menuItem(
                      _ExerciseAction.remove,
                      LucideIcons.trash2,
                      AppStrings.removeExercise,
                      color: AppColors.dangerFor(isDark),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Poznámka je jedna na cvik a ukáže se v každém tréninku.
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: ExerciseNoteField(
              note: exercise.note ?? '',
              onChanged: (text) => notifier.setExerciseNote(index, text),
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
                    Dismissible(
                      key: ValueKey(exercise.sets[s].id),
                      direction: DismissDirection.endToStart,
                      onDismissed: (_) {
                        notifier.removeSet(index, s);
                        // Gesto uživatel zná — nápověda už není potřeba.
                        ref.read(swipeTipProvider.notifier).dismiss();
                      },
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 16),
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.dangerFor(isDark),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.delete_outline,
                          color: Colors.white,
                          semanticLabel: AppStrings.removeSet,
                        ),
                      ),
                      child: Semantics(
                        customSemanticsActions: {
                          const CustomSemanticsAction(
                            label: AppStrings.removeSet,
                          ): () => notifier.removeSet(index, s),
                        },
                        child: WorkoutSetRow(
                          set: exercise.sets[s],
                          useLbs: useLbs,
                          isCurrent: s == currentSet,
                          onWeightChanged: (kg) => notifier.updateSet(
                            exerciseIndex: index,
                            setIndex: s,
                            weight: kg,
                            clearWeight: kg == null,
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

  static PopupMenuItem<_ExerciseAction> _menuItem(
    _ExerciseAction value,
    IconData icon,
    String label, {
    Color? color,
  }) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 12),
          Text(label, style: TextStyle(color: color)),
        ],
      ),
    );
  }
}

/// Potvrzovací dialog; vrací true, když uživatel akci potvrdil.
Future<bool> _confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text(AppStrings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: AppColors.dangerFor(isDark),
                  foregroundColor: Colors.white,
                )
              : null,
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
