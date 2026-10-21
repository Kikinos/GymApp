import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../domain/entities/active_workout.dart';
import '../../providers/active_workout_provider.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/history_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/section_header.dart';

/// Profil, souhrnné statistiky a nastavení.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final profile = ref.watch(profileProvider);
    final stats = ref.watch(profileStatsProvider);
    final recordCount = ref.watch(personalRecordCountProvider);
    final settings = ref.watch(settingsProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
          children: [
            _ProfileHeader(
              username: profile.value?.username ?? '',
              createdAt: profile.value?.createdAt,
            ),
            const SizedBox(height: 18),
            _StatsCard(
              workouts: stats.value?.totalWorkouts,
              durationSeconds: stats.value?.totalDurationSeconds,
              records: recordCount.value,
            ),
            const SizedBox(height: 20),
            const SectionHeader(title: AppStrings.settings),
            settings.when(
              data: (s) => _SettingsCard(settings: s),
              loading: () => const AppCard(
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
              error: (_, __) => AppCard(
                child: Text(
                  AppStrings.errorLoadFailed,
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
            const SizedBox(height: 16),
            AppCard(
              padding: const EdgeInsets.fromLTRB(17, 16, 14, 16),
              onTap: () => _confirmSignOut(context, ref),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      AppStrings.signOut,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: AppColors.dangerFor(isDark),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 20,
                    color: AppColors.dangerFor(isDark),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              AppStrings.dataAttribution,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: isDark ? AppColors.dim : AppColors.lightDim,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.signOutConfirmTitle),
        content: const Text(AppStrings.signOutConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerFor(isDark),
              foregroundColor: Colors.white,
            ),
            child: const Text(AppStrings.signOut),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    // Rozpracovaný trénink je uložený lokálně bez vazby na uživatele —
    // kdyby zůstal, další přihlášený by ho dostal nabídnutý k obnovení.
    ref.read(activeWorkoutProvider.notifier).clear();
    try {
      final repo = await ref.read(workoutRepositoryProvider.future);
      await repo.clearDraft();
    } catch (e, st) {
      developer.log('clearDraft on sign-out failed', error: e, stackTrace: st);
    }
    await ref.read(authRepositoryProvider).signOut();
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.username, required this.createdAt});

  final String username;
  final DateTime? createdAt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final initial = username.isEmpty ? '?' : username[0].toUpperCase();
    final since = createdAt == null
        ? null
        : DateFormat('LLLL yyyy', 'cs').format(createdAt!.toLocal());

    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: isDark
                ? AppColors.surfaceVariant
                : AppColors.lightSurfaceVariant,
            border: Border.all(
              color: isDark ? AppColors.outline : AppColors.lightOutline,
            ),
          ),
          child: Text(
            initial,
            style: theme.textTheme.headlineLarge?.copyWith(
              fontSize: 24,
              color: AppColors.readableAccent(isDark),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                username,
                style: theme.textTheme.headlineLarge?.copyWith(fontSize: 28),
              ),
              if (since != null) ...[
                const SizedBox(height: 5),
                Text(
                  '@$username · od $since',
                  style: theme.textTheme.bodyMedium?.copyWith(fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StatsCard extends StatelessWidget {
  const _StatsCard({
    required this.workouts,
    required this.durationSeconds,
    required this.records,
  });

  final int? workouts;
  final int? durationSeconds;
  final int? records;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final divider = BorderSide(
      color: isDark ? AppColors.outline : AppColors.lightOutline,
    );
    final hours = (durationSeconds ?? 0) ~/ 3600;

    return AppCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _Stat(
                value: workouts?.toString() ?? '–',
                label: AppStrings.statWorkouts,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(border: Border(left: divider)),
              child: const SizedBox(width: 0),
            ),
            Expanded(
              child: _Stat(
                value: durationSeconds == null ? '–' : '$hours',
                unit: 'h',
                label: AppStrings.statTime,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(border: Border(left: divider)),
              child: const SizedBox(width: 0),
            ),
            Expanded(
              child: _Stat(
                value: records?.toString() ?? '–',
                label: AppStrings.statRecords,
                highlighted: true,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.value,
    required this.label,
    this.unit,
    this.highlighted = false,
  });

  final String value;
  final String label;
  final String? unit;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      child: Column(
        children: [
          Text.rich(
            TextSpan(
              text: value,
              children: [
                if (unit != null)
                  TextSpan(
                    text: ' $unit',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 13),
                  ),
              ],
            ),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge?.copyWith(
              fontSize: 23,
              letterSpacing: -0.5,
              color: highlighted ? AppColors.readableAccent(isDark) : null,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(fontSize: 9),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends ConsumerWidget {
  const _SettingsCard({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final notifier = ref.read(settingsProvider.notifier);
    final divider = Divider(
      height: 1,
      color: isDark ? AppColors.outline : AppColors.lightOutline,
    );

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _SettingRow(
            label: AppStrings.darkMode,
            trailing: Switch(
              value: settings.isDarkMode,
              onChanged: (_) => notifier.toggleDarkMode(),
            ),
          ),
          divider,
          _SettingRow(
            label: AppStrings.units,
            trailing: _UnitToggle(
              useLbs: settings.useLbs,
              onChanged: (lbs) {
                if (lbs != settings.useLbs) notifier.toggleWeightUnit();
              },
            ),
          ),
          divider,
          _SettingRow(
            label: AppStrings.defaultRest,
            trailing: _DefaultRestField(
              seconds: settings.defaultRestSeconds,
              onSaved: notifier.setDefaultRest,
            ),
          ),
          divider,
          _SettingRow(
            label: AppStrings.reminder,
            trailing: Switch(
              value: settings.morningReminderEnabled,
              onChanged: (v) => notifier.setMorningReminder(enabled: v),
            ),
          ),
          if (settings.morningReminderEnabled) ...[
            divider,
            InkWell(
              onTap: () => _pickReminderTime(
                context,
                ref,
                settings.morningReminderTime,
              ),
              child: _SettingRow(
                label: AppStrings.reminderTime,
                trailing: Text(
                  settings.morningReminderTime,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: AppColors.readableAccent(isDark),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.label, required this.trailing});

  final String label;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.textTheme.titleMedium?.color,
                  fontSize: 15,
                ),
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }
}

/// Segmentový přepínač KG / LBS.
class _UnitToggle extends StatelessWidget {
  const _UnitToggle({required this.useLbs, required this.onChanged});

  final bool useLbs;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget segment(String label, bool lbs) {
      final selected = useLbs == lbs;
      return Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: () => onChanged(lbs),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: selected
                    ? AppColors.onPrimary
                    : (isDark ? AppColors.onSurface : AppColors.lightOnSurface),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color:
            isDark ? AppColors.surfaceVariant : AppColors.lightSurfaceVariant,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          segment('KG', false),
          const SizedBox(width: 4),
          segment('LBS', true),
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
  final time = '${picked.hour.toString().padLeft(2, '0')}:'
      '${picked.minute.toString().padLeft(2, '0')}';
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
    return SizedBox(
      width: 84,
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        keyboardType: TextInputType.number,
        textAlign: TextAlign.end,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(4),
        ],
        decoration: const InputDecoration(
          isDense: true,
          suffixText: 's',
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 8),
        ),
        onSubmitted: (_) => _commit(),
      ),
    );
  }
}
