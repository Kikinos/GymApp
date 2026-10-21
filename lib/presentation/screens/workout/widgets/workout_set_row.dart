import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/weight_formatter.dart';
import '../../../../domain/entities/active_workout.dart';

/// Hlavička tabulky sérií: SÉRIE · MINULE · KG · OPAK. · ✓
class WorkoutSetHeader extends StatelessWidget {
  const WorkoutSetHeader({required this.useLbs, super.key});

  final bool useLbs;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
          fontSize: 10,
          letterSpacing: 1.2,
        );
    return ExcludeSemantics(
      child: Row(
        children: [
          SizedBox(width: 30, child: Text('SÉRIE', style: style)),
          Expanded(flex: 2, child: Text('MINULE', style: style)),
          Expanded(flex: 3, child: Text(useLbs ? 'LBS' : 'KG', style: style)),
          const SizedBox(width: 8),
          Expanded(flex: 3, child: Text('OPAK.', style: style)),
          const SizedBox(width: 52),
        ],
      ),
    );
  }
}

/// Jeden řádek série: číslo, minulý výkon, váha, opakování a odškrtnutí.
class WorkoutSetRow extends StatelessWidget {
  const WorkoutSetRow({
    required this.set,
    required this.useLbs,
    required this.isCurrent,
    required this.onWeightChanged,
    required this.onRepsChanged,
    required this.onToggle,
    super.key,
  });

  final ActiveSet set;
  final bool useLbs;

  /// Série, která je na řadě — zvýrazní se.
  final bool isCurrent;

  /// Váha v kilogramech (převod z liber řeší řádek sám).
  final ValueChanged<double> onWeightChanged;
  final ValueChanged<int> onRepsChanged;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.readableAccent(isDark);
    final done = set.isCompleted;
    final dim = done ? 0.55 : 1.0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 30,
            child: Text(
              '${set.setNumber}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: isCurrent ? accent : theme.colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              set.previousBest ?? '—',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: isDark ? AppColors.dim : AppColors.lightDim,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Opacity(
              opacity: dim,
              child: _NumberField(
                value: _weightText(set.weight),
                decimal: true,
                highlighted: isCurrent,
                semanticLabel: 'Série ${set.setNumber}, váha',
                onChanged: (text) {
                  final kg = parseWeightToKg(text, useLbs: useLbs);
                  if (kg != null) onWeightChanged(kg.clamp(0, 1000).toDouble());
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Opacity(
              opacity: dim,
              child: _NumberField(
                value: '${set.reps}',
                highlighted: isCurrent,
                semanticLabel: 'Série ${set.setNumber}, opakování',
                onChanged: (text) {
                  final reps = int.tryParse(text);
                  if (reps != null) onRepsChanged(reps.clamp(0, 999));
                },
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            height: 44,
            child: IconButton(
              tooltip: done ? AppStrings.uncompleteSet : AppStrings.completeSet,
              onPressed: () {
                HapticFeedback.lightImpact();
                onToggle();
              },
              style: IconButton.styleFrom(
                backgroundColor: done ? AppColors.primary : Colors.transparent,
                side: BorderSide(
                  color: done
                      ? AppColors.primary
                      : (isDark ? AppColors.outline : AppColors.lightOutline),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11),
                ),
              ),
              icon: Icon(
                Icons.check,
                size: 20,
                color: done ? AppColors.onPrimary : Colors.transparent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _weightText(double? kg) {
    if (kg == null) return '';
    final value = useLbs ? kgToLbs(kg) : kg;
    final rounded = (value * 10).round() / 10;
    final text = rounded == rounded.roundToDouble()
        ? rounded.toStringAsFixed(0)
        : rounded.toStringAsFixed(1);
    return text.replaceAll('.', ',');
  }
}

/// Číselné pole, které při psaní nepřepisuje to, co uživatel zadává.
///
/// Controller žije ve stavu widgetu. Zvenku se text přepíše jen tehdy,
/// když pole nemá fokus — dřív se controller vytvářel v build() a každou
/// sekundu (s tikáním stopek) se rozepsaná hodnota resetovala.
class _NumberField extends StatefulWidget {
  const _NumberField({
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
    this.decimal = false,
    this.highlighted = false,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final String semanticLabel;
  final bool decimal;
  final bool highlighted;

  @override
  State<_NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<_NumberField> {
  late final TextEditingController _controller;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.value);
    _focus = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _NumberField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus && widget.value != _controller.text) {
      _controller.text = widget.value;
    }
  }

  void _onFocusChange() {
    // Po opuštění pole ukázat hodnotu tak, jak ji appka uložila.
    if (!_focus.hasFocus && widget.value != _controller.text) {
      _controller.text = widget.value;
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
    final borderColor = widget.highlighted
        ? AppColors.readableAccent(isDark)
        : (isDark ? AppColors.outline : AppColors.lightOutline);

    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: color, width: width),
        );

    return Semantics(
      label: widget.semanticLabel,
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        onChanged: widget.onChanged,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.numberWithOptions(decimal: widget.decimal),
        textInputAction: TextInputAction.next,
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            RegExp(widget.decimal ? '[0-9.,]' : '[0-9]'),
          ),
          LengthLimitingTextInputFormatter(6),
        ],
        style: theme.textTheme.titleSmall?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        decoration: InputDecoration(
          isDense: true,
          filled: true,
          fillColor: isDark ? AppColors.background : AppColors.lightSurface,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: border(borderColor),
          enabledBorder: border(borderColor, widget.highlighted ? 1.5 : 1),
          focusedBorder: border(AppColors.readableAccent(isDark), 2),
        ),
      ),
    );
  }
}
