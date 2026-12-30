import 'dart:convert';

import 'package:gym_log/domain/entities/app_settings.dart';
import 'package:gym_log/domain/repositories/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _settingsKey = 'app_settings';

/// Settings repository using SharedPreferences.
class SettingsRepositoryImpl implements SettingsRepository {
  SettingsRepositoryImpl(this._prefs);

  final SharedPreferences _prefs;

  @override
  Future<AppSettings> getSettings() async {
    final json = _prefs.getString(_settingsKey);
    if (json == null) return const AppSettings();
    try {
      final data = jsonDecode(json) as Map<String, dynamic>;
      return AppSettings(
        themeMode: _readThemeMode(data),
        useLbs: data['useLbs'] as bool? ?? false,
        defaultRestSeconds: data['defaultRestSeconds'] as int? ?? 90,
        morningReminderEnabled:
            data['morningReminderEnabled'] as bool? ?? false,
        morningReminderTime: data['morningReminderTime'] as String? ?? '07:00',
        weeklyGoal: ((data['weeklyGoal'] as num?)?.toInt() ??
                AppSettings.defaultWeeklyGoal)
            .clamp(AppSettings.minWeeklyGoal, AppSettings.maxWeeklyGoal),
      );
    } catch (_) {
      return const AppSettings();
    }
  }

  /// Starší verze ukládaly jen `isDarkMode` (true/false) — taková volba
  /// se zachová, nová instalace začíná podle systému.
  static AppThemeMode _readThemeMode(Map<String, dynamic> data) {
    final name = data['themeMode'] as String?;
    for (final mode in AppThemeMode.values) {
      if (mode.name == name) return mode;
    }
    final legacy = data['isDarkMode'] as bool?;
    if (legacy == null) return AppThemeMode.system;
    return legacy ? AppThemeMode.dark : AppThemeMode.light;
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final data = {
      'themeMode': settings.themeMode.name,
      'useLbs': settings.useLbs,
      'defaultRestSeconds': settings.defaultRestSeconds,
      'morningReminderEnabled': settings.morningReminderEnabled,
      'morningReminderTime': settings.morningReminderTime,
      'weeklyGoal': settings.weeklyGoal,
    };
    await _prefs.setString(_settingsKey, jsonEncode(data));
  }
}
