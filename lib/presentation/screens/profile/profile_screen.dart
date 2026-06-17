import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/duration_formatter.dart';
import '../../../core/theme/app_decorations.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/section_header.dart';

/// Profile and settings screen.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    final stats = ref.watch(profileStatsProvider);
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const GymAppBar(title: AppStrings.profile),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          profile.when(
            data: (p) {
              if (p == null) return const SizedBox.shrink();
              final initials = p.username.isNotEmpty
                  ? p.username.substring(0, 1).toUpperCase()
                  : '?';
              return Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: AppDecorations.accentGradient,
                    ),
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: AppColors.surface,
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 32,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(p.username, style: Theme.of(context).textTheme.titleLarge),
                  Text(
                    '${AppStrings.memberSince} ${DateFormat('d. M. yyyy').format(p.createdAt)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              );
            },
            loading: () => const CircularProgressIndicator(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 24),
          stats.when(
            data: (s) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _StatRow(label: AppStrings.totalWorkouts, value: '${s.totalWorkouts}'),
                    _StatRow(
                      label: AppStrings.totalTimeTrained,
                      value: formatDurationShort(s.totalDurationSeconds),
                    ),
                    if (s.favoriteExerciseName != null)
                      _StatRow(
                        label: AppStrings.favoriteExercise,
                        value: s.favoriteExerciseName!,
                      ),
                  ],
                ),
              ),
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 24),
          Text(AppStrings.settings, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          settings.when(
            data: (s) => Column(
              children: [
                SwitchListTile(
                  title: const Text(AppStrings.darkMode),
                  value: s.isDarkMode,
                  onChanged: (_) => ref.read(settingsProvider.notifier).toggleDarkMode(),
                ),
                SwitchListTile(
                  title: const Text(AppStrings.weightUnit),
                  subtitle: Text(s.useLbs ? 'lbs' : 'kg'),
                  value: s.useLbs,
                  onChanged: (_) => ref.read(settingsProvider.notifier).toggleWeightUnit(),
                ),
                ListTile(
                  title: const Text(AppStrings.defaultRest),
                  subtitle: Text('${s.defaultRestSeconds} s'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove),
                        onPressed: () => ref
                            .read(settingsProvider.notifier)
                            .setDefaultRest((s.defaultRestSeconds - 15).clamp(30, 300)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add),
                        onPressed: () => ref
                            .read(settingsProvider.notifier)
                            .setDefaultRest((s.defaultRestSeconds + 15).clamp(30, 300)),
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  title: const Text(AppStrings.morningReminder),
                  value: s.morningReminderEnabled,
                  onChanged: (v) async {
                    await ref.read(settingsProvider.notifier).setMorningReminder(enabled: v);
                    final notification = ref.read(notificationServiceProvider);
                    await notification.scheduleMorningReminder(
                      time: s.morningReminderTime,
                      enabled: v,
                    );
                  },
                ),
              ],
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: () async {
              await ref.read(authRepositoryProvider).signOut();
              // Router redirect po odhlášení — nevolat ref po dispose.
            },
            child: const Text(AppStrings.signOut),
          ),
        ],
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: Theme.of(context).textTheme.titleSmall),
        ],
      ),
    );
  }
}
