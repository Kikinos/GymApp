import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/utils/czech_plural.dart';
import 'package:gym_log/core/utils/duration_formatter.dart';
import 'package:gym_log/core/utils/weight_formatter.dart';
import 'package:gym_log/domain/entities/exercise_progress.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/presentation/providers/history_provider.dart';
import 'package:gym_log/presentation/providers/settings_provider.dart';
import 'package:gym_log/presentation/widgets/error_view.dart';
import 'package:gym_log/presentation/widgets/record_badge.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';
import 'package:gym_log/presentation/widgets/stat_tile.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Detail uloženého tréninku: cviky v pořadí, jak se cvičily, s poznámkou
/// a sériemi. Cviky s osobním rekordem jsou zvýrazněné i s rekordní sérií.
/// Klepnutí na cvik otevře jeho detail.
class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({required this.sessionId, super.key});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionDetailProvider(sessionId));
    final exercises = ref.watch(workoutExercisesProvider(sessionId));
    final useLbs = ref.watch(settingsProvider).value?.useLbs ?? false;
    final recordCount = ref.watch(
      recordCountBySessionProvider
          .select((counts) => counts.valueOrNull?[sessionId] ?? 0),
    );
    final records =
        ref.watch(sessionRecordsProvider(sessionId)).valueOrNull ?? const {};

    return Scaffold(
      appBar: AppBar(title: const Text('Detail tréninku')),
      body: session.when(
        data: (s) {
          if (s == null) return const Center(child: Text('Trénink nenalezen.'));
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      s.routineName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (recordCount > 0) ...[
                    const SizedBox(width: 10),
                    RecordBadge(count: recordCount),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                DateFormat('EEEE d. M. yyyy · HH:mm', 'cs')
                    .format(s.startedAt.toLocal()),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              _SummaryCard(
                durationSeconds: s.durationSeconds ?? 0,
                exercises: exercises.valueOrNull,
                useLbs: useLbs,
              ),
              if (s.notes != null) ...[
                const SizedBox(height: 12),
                Text(
                  s.notes!,
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              ],
              const SizedBox(height: 24),
              exercises.when(
                data: (list) {
                  if (list.isEmpty) {
                    return const Text('Žádné zaznamenané série.');
                  }
                  final owners = assignRecords(list, records);
                  return Column(
                    children: [
                      for (final (i, exercise) in list.indexed)
                        _ExerciseCard(
                          exercise: exercise,
                          useLbs: useLbs,
                          record: owners[i],
                          sessionId: sessionId,
                          sessionStart: s.startedAt,
                        ),
                    ],
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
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

/// Přiřadí rekordy kartám cviků (index v [exercises] → rekord). Cvik se
/// může v tréninku objevit víckrát; rekord dostane jen jedna karta — ta,
/// v jejíchž sériích rekordní série je, jinak první výskyt cviku.
@visibleForTesting
Map<int, PersonalRecord> assignRecords(
  List<WorkoutExercise> exercises,
  Map<String, PersonalRecord> records,
) {
  final owners = <int, PersonalRecord>{};
  final assigned = <String>{};
  for (final matchSet in [true, false]) {
    for (final (i, exercise) in exercises.indexed) {
      final r = records[exercise.exerciseId];
      if (r == null || assigned.contains(exercise.exerciseId)) continue;
      if (matchSet &&
          !exercise.sets.any((s) => s.reps == r.reps && s.weight == r.weight)) {
        continue;
      }
      owners[i] = r;
      assigned.add(exercise.exerciseId);
    }
  }
  return owners;
}

/// Délka, počet sérií a objem (součet váha × opakování) tréninku.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.durationSeconds,
    required this.exercises,
    required this.useLbs,
  });

  final int durationSeconds;

  /// null = cviky se ještě načítají.
  final List<WorkoutExercise>? exercises;
  final bool useLbs;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final divider = BorderSide(
      color: isDark ? AppColors.outline : AppColors.lightOutline,
    );
    final list = exercises;
    final sets = list?.fold<int>(0, (sum, e) => sum + e.sets.length);
    final volume = list == null ? null : workoutVolumeKg(list);

    return AppCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: StatTile(
                centered: true,
                value: formatDurationShort(durationSeconds),
                label: AppStrings.statDuration,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(border: Border(left: divider)),
              child: const SizedBox(width: 0),
            ),
            Expanded(
              child: StatTile(
                centered: true,
                value: sets?.toString() ?? '–',
                label: AppStrings.statSets,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(border: Border(left: divider)),
              child: const SizedBox(width: 0),
            ),
            Expanded(
              child: StatTile(
                centered: true,
                value:
                    volume == null ? '–' : formatVolume(volume, useLbs: useLbs),
                label: AppStrings.statVolume,
                highlighted: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseCard extends StatelessWidget {
  const _ExerciseCard({
    required this.exercise,
    required this.useLbs,
    required this.record,
    required this.sessionId,
    required this.sessionStart,
  });

  final WorkoutExercise exercise;
  final bool useLbs;

  /// Osobní rekord cviku, pokud padl v tomto tréninku.
  final PersonalRecord? record;
  final String sessionId;
  final DateTime sessionStart;

  /// Pořadí rekordní série v [exercise] (první série se stejnou vahou
  /// a opakováními), nebo -1.
  int _recordSetIndex() {
    final r = record;
    if (r == null) return -1;
    return exercise.sets
        .indexWhere((s) => s.reps == r.reps && s.weight == r.weight);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final dim = isDark ? AppColors.dim : AppColors.lightDim;
    final accent = AppColors.readableAccent(isDark);
    final recordIndex = _recordSetIndex();
    final r = record;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        highlighted: r != null,
        onTap: () => context.push('/exercise/${exercise.exerciseId}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                // Název smí zabrat celou šířku; odznak stojí hned za ním.
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          exercise.exerciseName,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      if (r != null) ...[
                        const SizedBox(width: 8),
                        const RecordBadge(count: 1),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(LucideIcons.chevronRight, size: 18, color: dim),
              ],
            ),
            if (exercise.sets.isNotEmpty) const SizedBox(height: 8),
            for (final (i, set) in exercise.sets.indexed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      child: Text(
                        '${set.setNumber}.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: dim,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      set.weight == null
                          ? '${set.reps} opak.'
                          : '${formatWeight(set.weight, useLbs: useLbs)} '
                              '× ${set.reps}',
                      style: i == recordIndex
                          ? theme.textTheme.bodyMedium?.copyWith(
                              color: accent,
                              fontWeight: FontWeight.w700,
                            )
                          : theme.textTheme.bodyMedium,
                    ),
                    if (i == recordIndex) ...[
                      const SizedBox(width: 6),
                      Icon(LucideIcons.trophy, size: 14, color: accent),
                    ],
                  ],
                ),
              ),
            if (r != null) ...[
              const SizedBox(height: 10),
              _RecordInfo(
                record: r,
                sessionId: sessionId,
                sessionStart: sessionStart,
                useLbs: useLbs,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Krátké shrnutí rekordu: odhad 1RM (nebo opakování u cviků bez váhy)
/// a o kolik je lepší než nejlepší výkon z dřívějších tréninků.
class _RecordInfo extends ConsumerWidget {
  const _RecordInfo({
    required this.record,
    required this.sessionId,
    required this.sessionStart,
    required this.useLbs,
  });

  final PersonalRecord record;
  final String sessionId;
  final DateTime sessionStart;
  final bool useLbs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final history =
        ref.watch(exerciseProgressProvider(record.exerciseId)).valueOrNull;
    final previous = history == null
        ? null
        : previousBest(history, sessionId: sessionId, before: sessionStart);

    final e1rm = record.estimated1rm;
    final reps = record.reps;
    final String value;
    String? comparison;
    if (e1rm != null) {
      value = 'Odhad 1RM ${formatWeight(e1rm, useLbs: useLbs)}';
      final before = previous?.oneRepMax;
      // Rozdíl pod 0,05 by se zaokrouhlil na „o 0 kg víc“.
      if (before != null && e1rm - before >= 0.05) {
        comparison = 'o ${formatWeight(e1rm - before, useLbs: useLbs)} víc '
            'než předchozí rekord';
      }
    } else {
      value = czechPlural(reps ?? 0, 'opakování', 'opakování', 'opakování');
      final before = previous?.reps;
      if (before != null && reps != null && reps > before) {
        comparison = 'o ${reps - before} víc než předchozí maximum';
      }
    }
    if (previous != null && previous.isEmpty) {
      comparison = AppStrings.firstExerciseRecord;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: isDark ? 0.08 : 0.18),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            LucideIcons.trophy,
            size: 18,
            color: AppColors.readableAccent(isDark),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppStrings.newPersonalRecord,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  comparison == null ? value : '$value · $comparison',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
