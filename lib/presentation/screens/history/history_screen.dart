import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_strings.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../domain/entities/workout_session.dart';
import '../../providers/history_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';

/// Workout history screen grouped by month.
class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(workoutHistoryProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const GymAppBar(title: AppStrings.workoutHistory),
      body: history.when(
        data: (sessions) {
          if (sessions.isEmpty) {
            return const EmptyState(message: AppStrings.noHistory);
          }

          final grouped = <String, List<WorkoutSession>>{};
          for (final s in sessions) {
            final month = DateFormat('MMMM yyyy', 'cs').format(s.startedAt);
            grouped.putIfAbsent(month, () => []).add(s);
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(workoutHistoryProvider),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: grouped.length,
              itemBuilder: (context, index) {
                final month = grouped.keys.elementAt(index);
                final items = grouped[month]!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(month, style: Theme.of(context).textTheme.titleMedium),
                    ),
                    ...items.map((s) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            title: Text(s.routineName),
                            subtitle: Text(
                              '${DateFormat('d. M. yyyy').format(s.startedAt)} · '
                              '${formatDurationShort(s.durationSeconds ?? 0)} · '
                              '${s.setCount} sérií',
                            ),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => context.push('/history/${s.id}'),
                          ),
                        )),
                  ],
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }
}
