import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/theme/app_decorations.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../providers/history_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';

/// Home dashboard screen.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final lastWorkout = ref.watch(lastWorkoutProvider);
    final weekWorkouts = ref.watch(workoutsThisWeekProvider);
    final records = ref.watch(personalRecordsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const GymAppBar(title: AppStrings.home),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(lastWorkoutProvider);
          ref.invalidate(workoutsThisWeekProvider);
          ref.invalidate(personalRecordsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            profile.when(
              data: (p) => _HeroHeader(username: p?.username ?? ''),
              loading: () => const SizedBox(height: 120),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 20),
            weekWorkouts.when(
              data: (workouts) => _QuickStatsRow(workoutCount: workouts.length),
              loading: () => const SizedBox(height: 72),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 24),
            const SectionHeader(title: AppStrings.lastWorkout),
            lastWorkout.when(
              data: (w) {
                if (w == null) {
                  return const _GlowCard(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: EmptyState(message: AppStrings.noWorkoutsYet),
                    ),
                  );
                }
                return _GlowCard(
                  onTap: () => context.push('/history/${w.id}'),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(16),
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        gradient: AppDecorations.primaryGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        LucideIcons.dumbbell,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      w.routineName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    subtitle: Text(
                      '${DateFormat('d. M. yyyy').format(w.startedAt)} · '
                      '${formatDurationShort(w.durationSeconds ?? 0)}',
                    ),
                    trailing: Icon(
                      LucideIcons.chevronRight,
                      color: AppColors.primary.withValues(alpha: 0.7),
                    ),
                  ),
                );
              },
              loading: () => const _GlowCard(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: LinearProgressIndicator(),
                ),
              ),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 24),
            const SectionHeader(title: AppStrings.weeklySummary),
            weekWorkouts.when(
              data: (workouts) => _WeeklySummary(workouts: workouts),
              loading: () => const SizedBox(height: 48),
              error: (_, __) => const SizedBox.shrink(),
            ),
            const SizedBox(height: 24),
            const SectionHeader(title: AppStrings.personalRecords),
            records.when(
              data: (prs) {
                if (prs.isEmpty) {
                  return const _GlowCard(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Zatím žádné osobní rekordy.'),
                    ),
                  );
                }
                return Column(
                  children: prs.take(3).map((pr) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _GlowCard(
                        child: ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: AppColors.accent.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              LucideIcons.trophy,
                              color: AppColors.accent,
                              size: 20,
                            ),
                          ),
                          title: Text(pr.exerciseName),
                          subtitle: Text(
                            pr.maxWeight != null
                                ? '${pr.maxWeight} kg × ${pr.maxReps ?? 0}'
                                : '${pr.maxReps} opak.',
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroHeader extends StatelessWidget {
  const _HeroHeader({required this.username});

  final String username;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppDecorations.heroGradient,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppStrings.greeting,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.85),
                ),
          ),
          const SizedBox(height: 4),
          Text(
            username.isEmpty ? 'atlet' : username,
            style: Theme.of(context).textTheme.displayLarge?.copyWith(
                  fontSize: 30,
                  color: Colors.white,
                ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.flame, color: Colors.white, size: 16),
                SizedBox(width: 6),
                Text(
                  'Drž tempo — každý trénink se počítá',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickStatsRow extends StatelessWidget {
  const _QuickStatsRow({required this.workoutCount});

  final int workoutCount;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatChip(
            icon: LucideIcons.calendar,
            label: 'Tento týden',
            value: '$workoutCount',
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: _StatChip(
            icon: LucideIcons.target,
            label: 'Cíl',
            value: '4+',
            color: AppColors.accent,
          ),
        ),
      ],
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppDecorations.glowCard(isDark),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Theme.of(context).textTheme.labelSmall),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      color: color,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GlowCard extends StatelessWidget {
  const _GlowCard({required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          decoration: AppDecorations.glowCard(isDark),
          child: child,
        ),
      ),
    );
  }
}

class _WeeklySummary extends StatelessWidget {
  const _WeeklySummary({required this.workouts});

  final List<dynamic> workouts;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final days = List.generate(7, (i) {
      final day = weekStart.add(Duration(days: i));
      final hasWorkout = workouts.any((w) {
        final started = w.startedAt as DateTime;
        return started.year == day.year &&
            started.month == day.month &&
            started.day == day.day;
      });
      return (day, hasWorkout);
    });

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppDecorations.glowCard(isDark),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: days.map((d) {
          final (day, active) = d;
          final labels = ['Po', 'Út', 'St', 'Čt', 'Pá', 'So', 'Ne'];
          return Column(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: active ? AppDecorations.accentGradient : null,
                  color: active ? null : AppColors.surfaceVariant,
                ),
                child: active
                    ? const Icon(LucideIcons.check, size: 16, color: Colors.white)
                    : null,
              ),
              const SizedBox(height: 6),
              Text(
                labels[day.weekday - 1],
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: active ? AppColors.accent : null,
                      fontWeight: active ? FontWeight.w700 : null,
                    ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }
}
