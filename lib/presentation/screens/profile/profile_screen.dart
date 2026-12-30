import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/utils/weight_formatter.dart';
import 'package:gym_log/domain/entities/app_settings.dart';
import 'package:gym_log/presentation/providers/active_workout_provider.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/providers/history_provider.dart';
import 'package:gym_log/presentation/providers/settings_provider.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';
import 'package:gym_log/presentation/widgets/stat_tile.dart';
import 'package:gym_log/presentation/widgets/time_wheel_picker.dart';
import 'package:gym_log/presentation/widgets/weekly_goal_stepper.dart';
import 'package:intl/intl.dart';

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
              volumeKg: stats.value?.totalVolumeKg,
              records: recordCount.value,
              useLbs: settings.value?.useLbs ?? false,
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
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () => _confirmDeleteAccount(context, ref),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.dangerFor(isDark),
                ),
                child: const Text(AppStrings.deleteAccount),
              ),
            ),
            const SizedBox(height: 10),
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
    if (confirmed != true || !context.mounted) return;
    await _leave(context, ref, deleteAccount: false);
  }

  Future<void> _confirmDeleteAccount(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.deleteAccountTitle),
        content: const Text(AppStrings.deleteAccountBody),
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
            child: const Text(AppStrings.deleteAccount),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await _leave(context, ref, deleteAccount: true);
  }

  /// Odhlášení, nebo smazání účtu. V obou případech se ze zařízení smaže
  /// rozpracovaný trénink a lokální kopie rutin; při odhlášení zůstanou
  /// jen neodeslané změny rutin, po smazání účtu nic.
  Future<void> _leave(
    BuildContext context,
    WidgetRef ref, {
    required bool deleteAccount,
  }) async {
    // Vše potřebné se přečte před prvním čekáním: obrazovka může mezitím
    // zaniknout (přepnutí záložky) a WidgetRef by už nešel použít.
    // Případné „Zpět“ u smazané rutiny se tím potvrdí.
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    final navigator = Navigator.of(context, rootNavigator: true);
    final workoutNotifier = ref.read(activeWorkoutProvider.notifier);
    final user = ref.read(currentUserProvider);
    final workoutsFuture = ref.read(workoutRepositoryProvider.future);
    final routinesFuture = ref.read(routineRepositoryProvider.future);
    final auth = ref.read(authRepositoryProvider);

    // Synchronizace rutin může trvat několik sekund.
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const PopScope(
          canPop: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ),
    );

    // Smazání účtu potřebuje server; když selže, nic se neuklízí.
    if (deleteAccount) {
      try {
        await auth.deleteAccount();
      } catch (e, st) {
        developer.log('delete account failed', error: e, stackTrace: st);
        navigator.pop();
        messenger.showSnackBar(
          const SnackBar(content: Text(AppStrings.deleteAccountFailed)),
        );
        return;
      }
    }

    // Na sdíleném zařízení nesmí zůstat rozpracovaný trénink ani kopie
    // rutin čitelné po odhlášení.
    try {
      // discard počká na rozběhnutý zápis konceptu, který by jinak mohl
      // doběhnout až po smazání.
      await workoutNotifier.discard();
      final workouts = await workoutsFuture;
      await workouts.clearDraft();
      if (user != null) {
        final routines = await routinesFuture;
        await routines.clearLocalData(user.id, keepPending: !deleteAccount);
      }
    } catch (e, st) {
      developer.log(
        'local cleanup on sign-out failed',
        error: e,
        stackTrace: st,
      );
    }
    navigator.pop();
    if (!deleteAccount) await auth.signOut();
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
        // MMMM = genitiv („od prosince 2026“), LLLL by dal „od prosinec“.
        : DateFormat('MMMM yyyy', 'cs').format(createdAt!.toLocal());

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
    required this.volumeKg,
    required this.records,
    required this.useLbs,
  });

  final int? workouts;
  final int? durationSeconds;

  /// Celkový objem (váha × opakování) přes všechny tréninky v kg.
  final double? volumeKg;
  final int? records;
  final bool useLbs;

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
              child: StatTile(
                centered: true,
                value: workouts?.toString() ?? '–',
                label: AppStrings.statWorkouts,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(border: Border(left: divider)),
              child: const SizedBox(width: 0),
            ),
            Expanded(
              child: StatTile(
                centered: true,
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
              child: StatTile(
                centered: true,
                value: volumeKg == null
                    ? '–'
                    : formatVolume(volumeKg!, useLbs: useLbs),
                label: AppStrings.statVolume,
              ),
            ),
            DecoratedBox(
              decoration: BoxDecoration(border: Border(left: divider)),
              child: const SizedBox(width: 0),
            ),
            Expanded(
              child: StatTile(
                centered: true,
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
            label: AppStrings.appearance,
            trailing: _SegmentedToggle<AppThemeMode>(
              value: settings.themeMode,
              options: const [
                (AppThemeMode.system, AppStrings.themeSystem),
                (AppThemeMode.light, AppStrings.themeLight),
                (AppThemeMode.dark, AppStrings.themeDark),
              ],
              onChanged: notifier.setThemeMode,
            ),
          ),
          divider,
          _SettingRow(
            label: AppStrings.units,
            trailing: _SegmentedToggle<bool>(
              value: settings.useLbs,
              options: const [(false, 'KG'), (true, 'LBS')],
              onChanged: (lbs) {
                if (lbs != settings.useLbs) notifier.toggleWeightUnit();
              },
            ),
          ),
          divider,
          _SettingRow(
            label: AppStrings.weeklyGoal,
            trailing: WeeklyGoalStepper(
              value: settings.weeklyGoal,
              onChanged: notifier.setWeeklyGoal,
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
              onChanged: (v) async {
                final ok = await notifier.setMorningReminder(
                  enabled: v,
                  askExact: true,
                );
                if (ok && v && context.mounted) {
                  final exact = await ref
                      .read(notificationServiceProvider)
                      .canScheduleExact();
                  if (!exact && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(AppStrings.reminderMayBeLate),
                      ),
                    );
                  }
                }
                if (!ok && context.mounted) {
                  final available =
                      ref.read(notificationServiceProvider).isAvailable;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        available
                            ? AppStrings.notificationsDenied
                            : AppStrings.notificationsUnavailable,
                      ),
                    ),
                  );
                }
              },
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
        // Wrap místo Row: při velkém písmu se ovládací prvek přesune pod
        // popisek, místo aby přetekl. SizedBox roztáhne Wrap na celou šířku,
        // jinak by se smrskl na obsah a spaceBetween by nic nedělal.
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Text(
                label,
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.textTheme.titleMedium?.color,
                  fontSize: 15,
                ),
              ),
              trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// Segmentový přepínač (KG / LBS, vzhled aplikace).
class _SegmentedToggle<T> extends StatelessWidget {
  const _SegmentedToggle({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget segment(String label, T option) {
      final selected = value == option;
      return Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: () => onChanged(option),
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
          for (final (i, (option, label)) in options.indexed) ...[
            if (i > 0) const SizedBox(width: 4),
            segment(label, option),
          ],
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
  final picked = await showTimeWheelPicker(
    context,
    initialTime: initial,
    title: AppStrings.reminderTime,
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
