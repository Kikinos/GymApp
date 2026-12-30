import 'package:flutter/material.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/utils/calendar_grid.dart';
import 'package:gym_log/core/utils/czech_plural.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Měsíční kalendář historie. Dny, ve kterých proběhl trénink, jsou
/// zvýrazněné a dají se otevřít; víc tréninků v jednom dni ukáže číslo.
///
/// Mezi měsíci se přepíná šipkami nebo přejetím do strany. Do budoucnosti
/// za aktuální měsíc kalendář nepustí — žádné tréninky tam být nemůžou.
class HistoryCalendar extends StatelessWidget {
  const HistoryCalendar({
    required this.month,
    required this.counts,
    required this.onMonthChanged,
    required this.onDayTap,
    this.loading = false,
    this.today,
    super.key,
  });

  /// Zobrazený měsíc (jeho první den).
  final DateTime month;

  /// Počet tréninků podle dne (klíč bez času, viz [dayOf]).
  final Map<DateTime, int> counts;

  final ValueChanged<DateTime> onMonthChanged;

  /// Klepnutí na zvýrazněný den.
  final ValueChanged<DateTime> onDayTap;

  /// Data měsíce se ještě načítají (u názvu měsíce se točí kolečko).
  final bool loading;

  /// Dnešek; zadává se jen v testech.
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final now = today ?? DateTime.now();
    final canGoForward = month.isBefore(monthOf(now));
    final label = DateFormat('LLLL yyyy', 'cs').format(month);

    void previous() => onMonthChanged(addMonths(month, -1));
    void next() {
      if (canGoForward) onMonthChanged(addMonths(month, 1));
    }

    return AppCard(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 12),
      child: GestureDetector(
        // Přejetí doprava = starší měsíc, doleva = novější.
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0;
          if (velocity > 250) previous();
          if (velocity < -250) next();
        },
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: AppStrings.previousMonth,
                  icon: const Icon(LucideIcons.chevronLeft, size: 20),
                  onPressed: previous,
                ),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          // „prosinec 2026“ → „Prosinec 2026“.
                          label[0].toUpperCase() + label.substring(1),
                          style: theme.textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (loading) ...[
                        const SizedBox(width: 8),
                        const SizedBox.square(
                          dimension: 12,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: AppStrings.nextMonth,
                  icon: const Icon(LucideIcons.chevronRight, size: 20),
                  onPressed: canGoForward ? next : null,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (final name in AppStrings.weekdaysShort)
                  Expanded(
                    child: Text(
                      name.toUpperCase(),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10,
                        color: isDark ? AppColors.dim : AppColors.lightDim,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (final week in calendarWeeks(month))
              Row(
                children: [
                  for (final day in week)
                    Expanded(
                      child: AspectRatio(
                        aspectRatio: 1.15,
                        child: day == null
                            ? const SizedBox.shrink()
                            : _DayCell(
                                day: day,
                                count: counts[day] ?? 0,
                                isToday: day == dayOf(now),
                                onTap: () => onDayTap(day),
                              ),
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

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.count,
    required this.isToday,
    required this.onTap,
  });

  final DateTime day;
  final int count;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.readableAccent(isDark);
    final hasWorkout = count > 0;
    final foreground = hasWorkout
        ? AppColors.onPrimary
        : (isToday
            ? accent
            : (isDark ? AppColors.onBackground : AppColors.lightOnBackground));

    final dateLabel = DateFormat('d. MMMM', 'cs').format(day);
    final semantics = hasWorkout
        ? '$dateLabel, ${czechPlural(count, 'trénink', 'tréninky', 'tréninků')}'
        : dateLabel;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = (constraints.biggest.shortestSide - 4).clamp(0.0, 44.0);
        return Center(
          child: Semantics(
            label: semantics,
            button: hasWorkout,
            excludeSemantics: true,
            child: SizedBox.square(
              dimension: size,
              child: Material(
                color: hasWorkout ? AppColors.primary : Colors.transparent,
                shape: CircleBorder(
                  side: isToday && !hasWorkout
                      ? BorderSide(color: accent, width: 1.5)
                      : BorderSide.none,
                ),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: hasWorkout ? onTap : null,
                  child: Stack(
                    children: [
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              '${day.day}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: foreground,
                                fontWeight: hasWorkout || isToday
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Víc tréninků v jednom dni: malé číslo v rohu.
                      if (count > 1)
                        Positioned(
                          top: 0,
                          right: 0,
                          child: Container(
                            width: 15,
                            height: 15,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.onPrimary,
                            ),
                            padding: const EdgeInsets.all(2),
                            // Při velkém písmu se číslo zmenší, neořízne.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$count',
                                style: const TextStyle(
                                  fontSize: 9,
                                  height: 1,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
