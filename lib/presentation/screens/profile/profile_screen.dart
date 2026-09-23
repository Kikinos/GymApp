import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/utils/duration_formatter.dart';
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
                      color: AppColors.primary,
                    ),
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: AppColors.primary,
                      child: Text(
                        initials,
                        style: const TextStyle(
                          fontSize: 32,
                          color: AppColors.onPrimary,
                          fontWeight: FontWeight.w800,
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
                _DefaultRestField(
                  seconds: s.defaultRestSeconds,
                  onSaved: (seconds) => ref
                      .read(settingsProvider.notifier)
                      .setDefaultRest(seconds),
                ),
                SwitchListTile(
                  title: const Text(AppStrings.reminder),
                  subtitle: Text(s.morningReminderTime),
                  value: s.morningReminderEnabled,
                  onChanged: (v) => ref
                      .read(settingsProvider.notifier)
                      .setMorningReminder(enabled: v),
                ),
                ListTile(
                  enabled: s.morningReminderEnabled,
                  title: const Text(AppStrings.reminderTime),
                  subtitle: Text(s.morningReminderTime),
                  trailing: const Icon(Icons.schedule),
                  onTap: () => _pickReminderTime(context, ref, s.morningReminderTime),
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
            },
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).brightness == Brightness.dark
                  ? AppColors.primary
                  : AppColors.lightInk,
              side: BorderSide(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppColors.primary.withValues(alpha: 0.5)
                    : AppColors.lightInk.withValues(alpha: 0.45),
              ),
            ),
            child: const Text(AppStrings.signOut),
          ),
        ],
      ),
    );
  }
}

Future<void> _pickReminderTime(
  BuildContext context,
  WidgetRef ref,
  String current,
) async {
  final parts = current.split(':');
  final initial = TimeOfDay(
    hour: int.tryParse(parts.first) ?? 7,
    minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
  );
  final picked = await showTimePicker(
    context: context,
    initialTime: initial,
    builder: (context, child) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child ?? const SizedBox.shrink(),
      );
    },
  );
  if (picked == null) return;
  final time =
      '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
  await ref.read(settingsProvider.notifier).setMorningReminder(
        enabled: true,
        time: time,
      );
}

class _DefaultRestField extends StatefulWidget {
  const _DefaultRestField({required this.seconds, required this.onSaved});

  final int seconds;
  final ValueChanged<int> onSaved;

  @override
  State<_DefaultRestField> createState() => _DefaultRestFieldState();
}

class _DefaultRestFieldState extends State<_DefaultRestField> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: '${widget.seconds}');
    _focusNode = FocusNode()..addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant _DefaultRestField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focusNode.hasFocus && oldWidget.seconds != widget.seconds) {
      _controller.text = '${widget.seconds}';
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (!_focusNode.hasFocus) _commit();
  }

  void _commit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null || parsed < 1) {
      _controller.text = '${widget.seconds}';
      return;
    }
    final seconds = parsed.clamp(1, 3600);
    _controller.text = '$seconds';
    if (seconds != widget.seconds) widget.onSaved(seconds);
  }

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: const Text(AppStrings.defaultRest),
      subtitle: const Text('vteřiny'),
      trailing: SizedBox(
        width: 96,
        child: TextField(
          controller: _controller,
          focusNode: _focusNode,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(
            isDense: true,
            suffixText: 's',
          ),
          onSubmitted: (_) => _commit(),
        ),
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
    final onText = Theme.of(context).brightness == Brightness.dark
        ? AppColors.onBackground
        : AppColors.lightOnBackground;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: onText,
                ),
          ),
          Text(
            value,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: onText,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
      ),
    );
  }
}
