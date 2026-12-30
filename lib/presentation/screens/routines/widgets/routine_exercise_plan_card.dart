import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/theme/app_decorations.dart';
import 'package:gym_log/core/utils/weight_formatter.dart';
import 'package:gym_log/domain/entities/app_settings.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/presentation/providers/settings_provider.dart';
import 'package:gym_log/presentation/widgets/exercise_thumbnail.dart';
import 'package:uuid/uuid.dart';

/// Exercise block with set table (view or edit mode).
class RoutineExercisePlanCard extends ConsumerWidget {
  const RoutineExercisePlanCard({
    required this.exercise,
    this.index,
    this.onRemove,
    this.onChanged,
    this.onOpenDetail,
    super.key,
  });

  final RoutineExercise exercise;

  /// Pořadí v rutině (0 = první), kreslí se jako „01".
  final int? index;
  final VoidCallback? onRemove;
  final ValueChanged<RoutineExercise>? onChanged;

  /// Klepnutí na název cviku otevře jeho detail (jen když je zadané).
  final VoidCallback? onOpenDetail;

  bool get _editable => onChanged != null;

  Widget _tappableHeader(Widget header) {
    if (onOpenDetail == null) return header;
    return InkWell(
      onTap: onOpenDetail,
      borderRadius: BorderRadius.circular(12),
      child: header,
    );
  }

  void _updateSet(int index, RoutineSetPlan updated) {
    final sets = List<RoutineSetPlan>.from(exercise.sets);
    sets[index] = updated;
    onChanged!(exercise.copyWith(sets: sets));
  }

  void _addSet() {
    const uuid = Uuid();
    // Nová série převezme hodnoty té předchozí, stejně jako v tréninku.
    final last = exercise.sets.isEmpty ? null : exercise.sets.last;
    onChanged!(
      exercise.copyWith(
        sets: [
          ...exercise.sets,
          RoutineSetPlan(
            id: uuid.v4(),
            reps: last?.reps,
            weight: last?.weight,
          ),
        ],
      ),
    );
  }

  void _removeSet(int index) {
    if (exercise.sets.length <= 1) return;
    final sets = List<RoutineSetPlan>.from(exercise.sets)..removeAt(index);
    onChanged!(exercise.copyWith(sets: sets));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final useLbs = ref.watch(
      settingsProvider.select((s) => (s.value ?? const AppSettings()).useLbs),
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: AppDecorations.glowCard(isDark),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _tappableHeader(
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (index != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        (index! + 1).toString().padLeft(2, '0'),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: AppColors.readableAccent(isDark),
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      exercise.exerciseName,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: 17,
                          ),
                    ),
                  ),
                  if (exercise.exerciseGifUrl != null) ...[
                    const SizedBox(width: 12),
                    ExerciseThumbnail(
                      gifUrl: exercise.exerciseGifUrl!,
                      width: 46,
                      height: 46,
                      animated: false,
                      borderRadius: BorderRadius.circular(13),
                      iconSize: 20,
                    ),
                  ],
                  if (onRemove != null)
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      tooltip: AppStrings.removeExercise,
                      onPressed: onRemove,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _SetTableHeader(showActions: _editable, useLbs: useLbs),
            ...exercise.sets.asMap().entries.map((entry) {
              final index = entry.key;
              final set = entry.value;
              return _SetTableRow(
                setLabel: '${index + 1}',
                useLbs: useLbs,
                weight: set.weight,
                reps: set.reps,
                editable: _editable,
                canRemove: _editable && exercise.sets.length > 1,
                onRemove: () => _removeSet(index),
                onWeightChanged: (weight) => _updateSet(
                  index,
                  set.copyWith(weight: weight, clearWeight: weight == null),
                ),
                onRepsChanged: (reps) => _updateSet(
                  index,
                  set.copyWith(reps: reps, clearReps: reps == null),
                ),
              );
            }),
            if (_editable) ...[
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: _addSet,
                icon: const Icon(Icons.add, size: 20),
                label: const Text('Přidat sérii'),
                style: TextButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SetTableHeader extends StatelessWidget {
  const _SetTableHeader({required this.useLbs, this.showActions = false});

  final bool showActions;
  final bool useLbs;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          const _HeaderCell(AppStrings.set, flex: 2),
          _HeaderCell(useLbs ? 'lbs' : AppStrings.weight, flex: 3),
          const _HeaderCell(AppStrings.reps, flex: 3),
          if (showActions) const SizedBox(width: 36),
        ],
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.text, {required this.flex});

  final String text;
  final int flex;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.6),
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _SetTableRow extends StatelessWidget {
  const _SetTableRow({
    required this.setLabel,
    required this.useLbs,
    required this.weight,
    required this.reps,
    this.editable = false,
    this.canRemove = false,
    this.onRemove,
    this.onWeightChanged,
    this.onRepsChanged,
  });

  final String setLabel;
  final bool useLbs;
  final double? weight;
  final int? reps;
  final bool editable;
  final bool canRemove;
  final VoidCallback? onRemove;
  final ValueChanged<double?>? onWeightChanged;
  final ValueChanged<int?>? onRepsChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.surfaceVariant.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              setLabel,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.readableAccent(
                      Theme.of(context).brightness == Brightness.dark,
                    ),
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          Expanded(
            flex: 3,
            child: editable
                ? _SetValueField(
                    value: weight == null
                        ? ''
                        : formatWeightNumber(weight!, useLbs: useLbs),
                    hint: '—',
                    decimal: true,
                    onChanged: (text) {
                      if (text.trim().isEmpty) {
                        onWeightChanged?.call(null);
                        return;
                      }
                      final kg = parseWeightToKg(text.trim(), useLbs: useLbs);
                      // Stejné meze jako v databázi (0–1000 kg) — jinak by
                      // server rutinu odmítl.
                      if (kg != null) {
                        onWeightChanged?.call(kg.clamp(0, 1000).toDouble());
                      }
                    },
                  )
                : Text(
                    weight != null
                        ? formatWeightNumber(weight!, useLbs: useLbs)
                        : '—',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
          ),
          Expanded(
            flex: 3,
            child: editable
                ? _SetValueField(
                    value: reps?.toString() ?? '',
                    hint: '—',
                    onChanged: (text) {
                      if (text.trim().isEmpty) {
                        onRepsChanged?.call(null);
                        return;
                      }
                      final parsed = int.tryParse(text.trim());
                      if (parsed != null) {
                        onRepsChanged?.call(parsed.clamp(0, 999));
                      }
                    },
                  )
                : Text(reps != null ? '$reps' : '—'),
          ),
          if (canRemove)
            IconButton(
              onPressed: onRemove,
              icon: Icon(
                Icons.remove_circle_outline,
                size: 20,
                color:
                    Theme.of(context).colorScheme.error.withValues(alpha: 0.8),
              ),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              tooltip: 'Odebrat sérii',
            )
          else if (editable)
            const SizedBox(width: 36),
        ],
      ),
    );
  }
}

class _SetValueField extends StatefulWidget {
  const _SetValueField({
    required this.value,
    required this.hint,
    required this.onChanged,
    this.decimal = false,
  });

  final String value;
  final String hint;
  final bool decimal;
  final ValueChanged<String> onChanged;

  @override
  State<_SetValueField> createState() => _SetValueFieldState();
}

class _SetValueFieldState extends State<_SetValueField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
    // Po opuštění pole ukáže uloženou (případně oříznutou) hodnotu.
    _focusNode = FocusNode()
      ..addListener(() {
        if (!_focusNode.hasFocus && _controller.text != widget.value) {
          _controller.text = widget.value;
        }
      });
  }

  @override
  void didUpdateWidget(_SetValueField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && oldWidget.value != widget.value) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal),
      inputFormatters: [
        if (widget.decimal)
          FilteringTextInputFormatter.allow(RegExp('[0-9.,]'))
        else
          FilteringTextInputFormatter.digitsOnly,
      ],
      style: const TextStyle(fontWeight: FontWeight.w600),
      decoration: InputDecoration(
        hintText: widget.hint,
        isDense: true,
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: UnderlineInputBorder(
          borderSide:
              BorderSide(color: AppColors.primary.withValues(alpha: 0.6)),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 4),
      ),
      onChanged: widget.onChanged,
    );
  }
}
