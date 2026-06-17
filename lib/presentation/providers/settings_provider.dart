import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/active_workout.dart';
import '../../domain/entities/profile.dart';
import 'dependency_providers.dart';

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
    return repo.getSettings();
  }

  Future<void> updateSettings(AppSettings settings) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.saveSettings(settings);
    state = AsyncData(settings);
  }

  Future<void> toggleDarkMode() async {
    final current = state.value ?? const AppSettings();
    await updateSettings(current.copyWith(isDarkMode: !current.isDarkMode));
  }

  Future<void> toggleWeightUnit() async {
    final current = state.value ?? const AppSettings();
    await updateSettings(current.copyWith(useLbs: !current.useLbs));
  }

  Future<void> setDefaultRest(int seconds) async {
    final current = state.value ?? const AppSettings();
    await updateSettings(current.copyWith(defaultRestSeconds: seconds));
  }

  Future<void> setMorningReminder({required bool enabled, String? time}) async {
    final current = state.value ?? const AppSettings();
    await updateSettings(current.copyWith(
      morningReminderEnabled: enabled,
      morningReminderTime: time ?? current.morningReminderTime,
    ));
  }
}

/// Theme mode derived from settings.
final themeModeProvider = Provider<ThemeMode>((ref) {
  final settings = ref.watch(settingsProvider);
  return settings.when(
    data: (s) => s.isDarkMode ? ThemeMode.dark : ThemeMode.light,
    loading: () => ThemeMode.dark,
    error: (_, __) => ThemeMode.dark,
  );
});
