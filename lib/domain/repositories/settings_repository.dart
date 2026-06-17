import '../entities/active_workout.dart';

/// Local settings repository interface.
abstract class SettingsRepository {
  Future<AppSettings> getSettings();
  Future<void> saveSettings(AppSettings settings);
}
