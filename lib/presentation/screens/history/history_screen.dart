import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/utils/calendar_grid.dart';
import 'package:gym_log/core/utils/czech_plural.dart';
import 'package:gym_log/core/utils/duration_formatter.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/presentation/providers/history_provider.dart';
import 'package:gym_log/presentation/widgets/empty_state.dart';
import 'package:gym_log/presentation/widgets/error_view.dart';
import 'package:gym_log/presentation/widgets/history_calendar.dart';
import 'package:gym_log/presentation/widgets/record_badge.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Historie tréninků jako měsíční kalendář. Dny s tréninkem jsou
/// zvýrazněné a otevřou detail; pod kalendářem jsou tréninky měsíce.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// Měsíc zvolený uživatelem. Dokud nic nezvolí, ukazuje se měsíc
  /// posledního tréninku — jinak by po delší pauze viděl prázdný kalendář.
  DateTime? _month;

  @override
  Widget build(BuildContext context) {
    final last = ref.watch(lastWorkoutProvider);

    final Widget body;
    if (_month == null && last.isLoading && !last.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_month == null && last.hasError && !last.hasValue) {
      body = ErrorView(
        error: last.error,
        onRetry: () => ref.invalidate(lastWorkoutProvider),
      );
    } else if (_month == null && last.valueOrNull == null) {
      body = const EmptyState(
        message: AppStrings.noHistory,
        hint: AppStrings.noHistoryHint,
        icon: LucideIcons.history,
      );
    } else {
      final month = _month ??
          monthOf(last.valueOrNull?.startedAt.toLocal() ?? DateTime.now());
      body = _MonthView(
        month: month,
        latestId: last.valueOrNull?.id,
        onMonthChanged: (m) => setState(() => _month = m),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const GymAppBar(title: AppStrings.history),
      body: body,
    );
  }
}

class _MonthView extends ConsumerWidget {
  const _MonthView({
    required this.month,
    required this.latestId,
    required this.onMonthChanged,
  });

  final DateTime month;

  /// Poslední trénink vůbec — jeho karta je zvýrazněná.
  final String? latestId;
  final ValueChanged<DateTime> onMonthChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final async = ref.watch(historyMonthProvider(month));
    final recordCounts =
        ref.watch(recordCountBySessionProvider).valueOrNull ?? const {};
    final sessions = async.valueOrNull ?? const <WorkoutSession>[];
    final counts = countByDay(sessions, (s) => s.startedAt);

    Future<void> refresh() async {
      ref
        ..invalidate(recordCountBySessionProvider)
        ..invalidate(lastWorkoutProvider)
        ..invalidate(historyMonthProvider(month));
      await ref.read(historyMonthProvider(month).future);
    }

    void openDay(DateTime day) {
      final ofDay = [
        for (final s in sessions)
          if (dayOf(s.startedAt.toLocal()) == day) s,
      ];
      if (ofDay.isEmpty) return;
      if (ofDay.length == 1) {
        context.push('/history/${ofDay.single.id}');
        return;
      }
      _showDaySheet(context, day, ofDay, recordCounts);
    }

    final Widget content;
    if (async.hasError && sessions.isEmpty) {
      content = ErrorView(
        error: async.error,
        compact: true,
        onRetry: () => ref.invalidate(historyMonthProvider(month)),
      );
    } else if (async.isLoading && sessions.isEmpty) {
      // Kolečko se točí v hlavičce kalendáře.
      content = const SizedBox.shrink();
    } else if (sessions.isEmpty) {
      content = Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child:
            Text(AppStrings.monthNoWorkouts, style: theme.textTheme.bodyMedium),
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final s in sessions)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: _SessionEntry(
                session: s,
                highlighted: s.id == latestId,
                recordCount: recordCounts[s.id] ?? 0,
              ),
            ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          HistoryCalendar(
            month: month,
            counts: counts,
            loading: async.isLoading,
            onMonthChanged: onMonthChanged,
            onDayTap: openDay,
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: AppStrings.workoutsInMonth,
            trailing: sessions.isEmpty
                ? null
                : Text(
                    czechPlural(
                      sessions.length,
                      'trénink',
                      'tréninky',
                      'tréninků',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
          ),
          content,
        ],
      ),
    );
  }

  /// Víc tréninků v jednom dni: výběr v dolním panelu.
  static void _showDaySheet(
    BuildContext context,
    DateTime day,
    List<WorkoutSession> sessions,
    Map<String, int> recordCounts,
  ) {
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              Text(
                '${AppStrings.workoutsOnDay} '
                '${DateFormat('d. M. yyyy', 'cs').format(day)}',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 14),
              for (final s in sessions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _SessionCard(
                    session: s,
                    highlighted: false,
                    recordCount: recordCounts[s.id] ?? 0,
                    showTime: true,
                    onTap: () {
                      Navigator.pop(sheetContext);
                      context.push('/history/${s.id}');
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Den nad kartou tréninku.
class _SessionEntry extends StatelessWidget {
  const _SessionEntry({
    required this.session,
    required this.highlighted,
    required this.recordCount,
  });

  final WorkoutSession session;
  final bool highlighted;
  final int recordCount;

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
        _SessionCard(
          session: session,
          highlighted: highlighted,
          recordCount: recordCount,
          onTap: () => context.push('/history/${session.id}'),
        ),
      ],
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.highlighted,
    required this.recordCount,
    required this.onTap,
    this.showTime = false,
  });

  final WorkoutSession session;
  final bool highlighted;

  /// Kolik platných osobních rekordů padlo v tomto tréninku.
  final int recordCount;
  final VoidCallback onTap;

  /// Ukázat čas začátku (ve výběru víc tréninků jednoho dne).
  final bool showTime;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      highlighted: highlighted,
      padding: const EdgeInsets.fromLTRB(16, 15, 12, 15),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        session.routineName,
                        style: theme.textTheme.titleMedium,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (recordCount > 0) ...[
                      const SizedBox(width: 8),
                      RecordBadge(count: recordCount),
                    ],
                  ],
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 14,
                  children: [
                    if (showTime)
                      Text(
                        DateFormat('HH:mm').format(session.startedAt.toLocal()),
                        style: theme.textTheme.bodySmall,
                      ),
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
    );
  }
}
