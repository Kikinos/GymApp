import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/czech_plural.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../domain/entities/workout_session.dart';
import '../../providers/history_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_view.dart';
import '../../widgets/section_header.dart';

/// Historie tréninků jako časová osa.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(workoutHistoryProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const GymAppBar(title: AppStrings.history),
      body: history.when(
        data: (sessions) {
          if (sessions.isEmpty) {
            return const EmptyState(message: AppStrings.noHistory);
          }
          // Položky se připraví jednou mimo builder. Dřív se historie
          // seskupovala při každém překreslení a hledala přes elementAt(),
          // což dávalo kvadratickou složitost.
          final items = _buildItems(sessions);

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(workoutHistoryProvider);
              await ref.read(workoutHistoryProvider.future);
            },
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              itemCount: items.length,
              itemBuilder: (context, index) => _TimelineRow(
                item: items[index],
                isFirst: index == 0,
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => ErrorView(
          error: e,
          stackTrace: st,
          onRetry: () => ref.invalidate(workoutHistoryProvider),
        ),
      ),
    );
  }

  /// Vloží nadpis měsíce všude, kde začíná jiný než aktuální měsíc.
  static List<_TimelineItem> _buildItems(List<WorkoutSession> sessions) {
    final now = DateTime.now();
    final items = <_TimelineItem>[];
    String? lastMonth;
    var isLatest = true;

    for (final s in sessions) {
      final local = s.startedAt.toLocal();
      final monthKey = '${local.year}-${local.month}';
      final isCurrentMonth = local.year == now.year && local.month == now.month;
      if (monthKey != lastMonth && !isCurrentMonth) {
        items.add(
          _TimelineItem.month(
            DateFormat('LLLL yyyy', 'cs').format(local).toUpperCase(),
          ),
        );
      }
      lastMonth = monthKey;
      items.add(_TimelineItem.session(s, highlighted: isLatest));
      isLatest = false;
    }
    return items;
  }
}

class _TimelineItem {
  _TimelineItem.month(this.monthLabel)
      : session = null,
        highlighted = false;

  _TimelineItem.session(WorkoutSession this.session,
      {required this.highlighted})
      : monthLabel = null;

  final String? monthLabel;
  final WorkoutSession? session;
  final bool highlighted;
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.item, required this.isFirst});

  final _TimelineItem item;
  final bool isFirst;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final outline = isDark ? AppColors.outline : AppColors.lightOutline;
    final background =
        isDark ? AppColors.background : AppColors.lightBackground;
    final accent = AppColors.readableAccent(isDark);
    final session = item.session;

    return Stack(
      children: [
        // Svislá linka osy.
        Positioned(
          left: 9,
          top: isFirst ? 10 : 0,
          bottom: 0,
          child: Container(width: 1, color: outline),
        ),
        Positioned(
          left: session == null ? 4 : 3,
          top: session == null ? 1 : 3,
          child: Container(
            width: session == null ? 11 : 13,
            height: session == null ? 11 : 13,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: background,
              border: Border.all(
                width: 2,
                color: item.highlighted ? accent : outline,
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 34, bottom: 18),
          child: session == null
              ? Text(
                  item.monthLabel!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    fontSize: 10,
                    color: isDark ? AppColors.dim : AppColors.lightDim,
                  ),
                )
              : _SessionEntry(
                  session: session,
                  highlighted: item.highlighted,
                ),
        ),
      ],
    );
  }
}

class _SessionEntry extends StatelessWidget {
  const _SessionEntry({required this.session, required this.highlighted});

  final WorkoutSession session;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final local = session.startedAt.toLocal();
    final day = DateFormat('EEEE d. M.', 'cs').format(local).toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(day, style: theme.textTheme.labelSmall?.copyWith(fontSize: 10)),
        const SizedBox(height: 9),
        AppCard(
          highlighted: highlighted,
          padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
          onTap: () => context.push('/history/${session.id}'),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(session.routineName,
                        style: theme.textTheme.titleMedium),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 14,
                      children: [
                        Text(
                          formatDurationShort(session.durationSeconds ?? 0),
                          style: theme.textTheme.bodySmall,
                        ),
                        if (session.setCount > 0)
                          Text(
                            czechPlural(
                              session.setCount,
                              'série',
                              'série',
                              'sérií',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.textTheme.titleMedium?.color,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: theme.colorScheme.onSurface,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
