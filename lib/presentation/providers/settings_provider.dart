import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_log/domain/entities/active_workout.dart';
import 'package:gym_log/domain/entities/app_settings.dart';
import 'package:gym_log/domain/entities/profile.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';

/// Current user profile provider.
final profileProvider = FutureProvider<Profile?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return ref.watch(profileRepositoryProvider).getProfile(user.id);
});

/// Profile stats provider.
final profileStatsProvider = FutureProvider<ProfileStats>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const ProfileStats();
  return ref.watch(profileRepositoryProvider).getProfileStats(user.id);
});

/// App settings provider.
final settingsProvider =
    AsyncNotifierProvider<SettingsNotifier, AppSettings>(SettingsNotifier.new);

/// Settings state notifier.
class SettingsNotifier extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() async {
    final repo = await ref.watch(settingsRepositoryProvider.future);
    final settings = await repo.getSettings();
    // Při spuštění jen doplní chybějící připomínku (třeba po vynuceném
    // ukončení aplikace systém naplánovaná upozornění smaže).
    await _applyReminder(settings, keepPending: true);
    return settings;
  }

  Future<void> updateSettings(AppSettings settings) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.saveSettings(settings);
    state = AsyncData(settings);
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    final current = state.value ?? const AppSettings();
    await updateSettings(current.copyWith(themeMode: mode));
  }

  Future<void> toggleWeightUnit() async {
    final current = state.value ?? const AppSettings();
    await updateSettings(current.copyWith(useLbs: !current.useLbs));
  }

  Future<void> setWeeklyGoal(int goal) async {
    final current = state.value ?? const AppSettings();
    final clamped =
        goal.clamp(AppSettings.minWeeklyGoal, AppSettings.maxWeeklyGoal);
    if (clamped == current.weeklyGoal) return;
    await updateSettings(current.copyWith(weeklyGoal: clamped));
  }

  Future<void> setDefaultRest(int seconds) async {
    final current = state.value ?? const AppSettings();
    await updateSettings(current.copyWith(defaultRestSeconds: seconds));
  }

  /// Zapne/vypne ranní připomínku. Vrací false, když ji zapnout nešlo,
  /// protože uživatel notifikace v systému nepovolil.
  ///
  /// S [askExact] (při zapnutí přepínačem) se aplikace zároveň zeptá na
  /// přesné načasování — bez něj smí Android připomínku odložit až o hodinu.
  Future<bool> setMorningReminder({
    required bool enabled,
    String? time,
    bool askExact = false,
  }) async {
    if (enabled) {
      final notification = ref.read(notificationServiceProvider);
      try {
        await notification.initialize();
      } catch (_) {}
      if (!await notification.requestPermissions()) return false;
      if (askExact) await notification.requestExactScheduling();
    }
    final current = state.value ?? const AppSettings();
    final next = current.copyWith(
      morningReminderEnabled: enabled,
      morningReminderTime: time ?? current.morningReminderTime,
    );
    await updateSettings(next);
    await _applyReminder(next);
    return true;
  }

  Future<void> _applyReminder(
    AppSettings settings, {
    bool keepPending = false,
  }) async {
    final notification = ref.read(notificationServiceProvider);
    try {
      await notification.initialize();
      await notification.scheduleMorningReminder(
        time: settings.morningReminderTime,
        enabled: settings.morningReminderEnabled,
        keepPending: keepPending,
      );
    } catch (_) {}
  }
}

/// Theme mode derived from settings.
final themeModeProvider = Provider<ThemeMode>((ref) {
  final settings = ref.watch(settingsProvider);
  return settings.when(
    data: (s) => switch (s.themeMode) {
      AppThemeMode.system => ThemeMode.system,
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.dark => ThemeMode.dark,
    },
    loading: () => ThemeMode.system,
    error: (_, __) => ThemeMode.system,
  );
});
