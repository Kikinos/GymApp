import 'package:flutter/material.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';

/// Výběr času dvěma kolečky (hodiny 00–23 a minuty 00–59) ve spodním
/// panelu. Nahrazuje systémový ciferník: u 24hodinového ciferníku
/// zvýraznění vybrané hodiny překrývá sousední čísla. Slouží i pro délku
/// (hodiny a minuty), [hourCount] pak omezí počet hodin.
///
/// Vrací vybraný čas, nebo null, když uživatel panel zavřel.
Future<TimeOfDay?> showTimeWheelPicker(
  BuildContext context, {
  required TimeOfDay initialTime,
  required String title,
  int hourCount = 24,
}) {
  return showModalBottomSheet<TimeOfDay>(
    context: context,
    showDragHandle: true,
    // Panel smí být vyšší než výchozích 9/16 obrazovky.
    isScrollControlled: true,
    builder: (_) => TimeWheelSheet(
      initialTime: initialTime,
      title: title,
      hourCount: hourCount,
    ),
  );
}

/// Obsah panelu [showTimeWheelPicker].
class TimeWheelSheet extends StatefulWidget {
  const TimeWheelSheet({
    required this.initialTime,
    required this.title,
    this.hourCount = 24,
    super.key,
  });

  final TimeOfDay initialTime;
  final String title;

  /// Počet hodin na prvním kolečku (0 až hourCount − 1).
  final int hourCount;

  @override
  State<TimeWheelSheet> createState() => _TimeWheelSheetState();
}

class _TimeWheelSheetState extends State<TimeWheelSheet> {
  static const _itemExtent = 48.0;

  late int _hour = widget.initialTime.hour.clamp(0, widget.hourCount - 1);
  late int _minute = widget.initialTime.minute;
  late final _hourController = FixedExtentScrollController(initialItem: _hour);
  late final _minuteController =
      FixedExtentScrollController(initialItem: _minute);

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    // Na nízké obrazovce (telefon na šířku) jen tři řádky koleček.
    final visibleItems = MediaQuery.sizeOf(context).height < 560 ? 3 : 5;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            SizedBox(
              height: _itemExtent * visibleItems,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Pruh vybraného času za kolečky.
                  Container(
                    height: _itemExtent,
                    decoration: BoxDecoration(
                      color: AppColors.primary
                          .withValues(alpha: isDark ? 0.12 : 0.3),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _Wheel(
                        key: const ValueKey('hours'),
                        label: 'Hodiny',
                        controller: _hourController,
                        count: widget.hourCount,
                        selected: _hour,
                        itemExtent: _itemExtent,
                        onChanged: (v) => setState(() => _hour = v),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          ':',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: _selectedColor(isDark),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      _Wheel(
                        key: const ValueKey('minutes'),
                        label: 'Minuty',
                        controller: _minuteController,
                        count: 60,
                        selected: _minute,
                        itemExtent: _itemExtent,
                        onChanged: (v) => setState(() => _minute = v),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(AppStrings.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context)
                        .pop(TimeOfDay(hour: _hour, minute: _minute)),
                    child: const Text(AppStrings.save),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Color _selectedColor(bool isDark) =>
    isDark ? AppColors.primary : AppColors.lightOnBackground;

/// Jedno nekonečné kolečko s čísly 00 až [count] − 1.
class _Wheel extends StatelessWidget {
  const _Wheel({
    required this.label,
    required this.controller,
    required this.count,
    required this.selected,
    required this.itemExtent,
    required this.onChanged,
    super.key,
  });

  final String label;
  final FixedExtentScrollController controller;
  final int count;
  final int selected;
  final double itemExtent;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dim = isDark ? AppColors.onSurface : AppColors.lightOnSurface;

    return Semantics(
      label: label,
      value: selected.toString().padLeft(2, '0'),
      child: SizedBox(
        width: 84,
        child: ListWheelScrollView.useDelegate(
          controller: controller,
          itemExtent: itemExtent,
          physics: const FixedExtentScrollPhysics(),
          diameterRatio: 1.6,
          overAndUnderCenterOpacity: 0.45,
          onSelectedItemChanged: (i) => onChanged(i % count),
          childDelegate: ListWheelChildLoopingListDelegate(
            children: [
              for (var i = 0; i < count; i++)
                Center(
                  child: Text(
                    i.toString().padLeft(2, '0'),
                    style: i == selected
                        ? theme.textTheme.headlineMedium?.copyWith(
                            color: _selectedColor(isDark),
                            fontWeight: FontWeight.w700,
                          )
                        : theme.textTheme.titleLarge?.copyWith(color: dim),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
