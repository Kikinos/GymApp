import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_strings.dart';
import '../../widgets/error_view.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/utils/weight_formatter.dart';
import '../../providers/history_provider.dart';
import '../../providers/settings_provider.dart';

/// Session detail screen showing all logged sets.
class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({required this.sessionId, super.key});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionDetailProvider(sessionId));
    final sets = ref.watch(loggedSetsProvider(sessionId));
    final settings = ref.watch(settingsProvider);
    final useLbs = settings.value?.useLbs ?? false;

    return Scaffold(
      appBar: AppBar(title: const Text('Detail tréninku')),
      body: session.when(
        data: (s) {
          if (s == null) return const Center(child: Text('Trénink nenalezen.'));
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(s.routineName,
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(DateFormat('d. M. yyyy HH:mm').format(s.startedAt)),
              Text('Délka: ${formatDurationShort(s.durationSeconds ?? 0)}'),
              if (s.notes != null) ...[
                const SizedBox(height: 12),
                Text(
                  s.notes!,
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              ],
              const SizedBox(height: 24),
              sets.when(
                data: (loggedSets) {
                  if (loggedSets.isEmpty) {
                    return const Text('Žádné zaznamenané série.');
                  }
                  return Column(
                    children: loggedSets.map((set) {
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(set.exerciseName),
                          subtitle: Text(
                            'Série ${set.setNumber}: ${set.reps} opak. · '
                            '${formatWeight(set.weight, useLbs: useLbs)}',
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
                loading: () => const CircularProgressIndicator(),
                error: (e, st) =>
                    ErrorView(error: e, stackTrace: st, compact: true),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => ErrorView(error: e, stackTrace: st),
      ),
    );
  }
}
