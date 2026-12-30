import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/repositories/exercise_note_repository.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Textové pole pro poznámku ke cviku, do kterého se rovnou píše.
///
/// Text drží vlastní controller: zvenku ([note]) se přepíše jen tehdy,
/// když pole nemá fokus — jinak by průběžné ukládání vracelo kurzor.
class ExerciseNoteField extends StatefulWidget {
  const ExerciseNoteField({
    required this.note,
    required this.onChanged,
    super.key,
  });

  final String note;
  final ValueChanged<String> onChanged;

  @override
  State<ExerciseNoteField> createState() => _ExerciseNoteFieldState();
}

class _ExerciseNoteFieldState extends State<ExerciseNoteField> {
  late final _controller = TextEditingController(text: widget.note);
  final _focus = FocusNode();

  @override
  void didUpdateWidget(covariant ExerciseNoteField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus && widget.note != _controller.text) {
      _controller.text = widget.note;
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dim = isDark ? AppColors.dim : AppColors.lightDim;
    final outline = isDark ? AppColors.outline : AppColors.lightOutline;

    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: color),
        );

    return TextField(
      controller: _controller,
      focusNode: _focus,
      onChanged: widget.onChanged,
      minLines: 1,
      maxLines: 4,
      textCapitalization: TextCapitalization.sentences,
      // Stejný limit hlídá databáze (exercise_notes_note_length).
      inputFormatters: [
        LengthLimitingTextInputFormatter(exerciseNoteMaxLength),
      ],
      style: theme.textTheme.bodyMedium?.copyWith(fontSize: 14),
      decoration: InputDecoration(
        isDense: true,
        hintText: AppStrings.exerciseNoteHint,
        hintStyle: theme.textTheme.bodyMedium?.copyWith(
          fontSize: 14,
          color: dim,
        ),
        prefixIcon: Icon(LucideIcons.stickyNote, size: 16, color: dim),
        prefixIconConstraints: const BoxConstraints(minWidth: 38),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        filled: true,
        fillColor: isDark ? AppColors.background : AppColors.lightSurface,
        border: border(outline),
        enabledBorder: border(outline),
        focusedBorder: border(AppColors.readableAccent(isDark)),
      ),
    );
  }
}
