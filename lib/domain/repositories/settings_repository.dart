import 'package:gym_log/domain/entities/app_settings.dart';

/// Local settings repository interface.
abstract class SettingsRepository {
  Future<AppSettings> getSettings();
  Future<void> saveSettings(AppSettings settings);
}
