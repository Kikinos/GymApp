import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/active_workout.dart';
import '../../domain/repositories/settings_repository.dart';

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
        isDarkMode: data['isDarkMode'] as bool? ?? true,
        useLbs: data['useLbs'] as bool? ?? false,
        defaultRestSeconds: data['defaultRestSeconds'] as int? ?? 90,
        morningReminderEnabled: data['morningReminderEnabled'] as bool? ?? false,
        morningReminderTime: data['morningReminderTime'] as String? ?? '07:00',
      );
    } catch (_) {
      return const AppSettings();
    }
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    final data = {
      'isDarkMode': settings.isDarkMode,
      'useLbs': settings.useLbs,
      'defaultRestSeconds': settings.defaultRestSeconds,
      'morningReminderEnabled': settings.morningReminderEnabled,
      'morningReminderTime': settings.morningReminderTime,
    };
    await _prefs.setString(_settingsKey, jsonEncode(data));
  }
}
