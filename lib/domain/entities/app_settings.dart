/// Vzhled aplikace: podle systému, nebo napevno světlý / tmavý.
enum AppThemeMode { system, light, dark }

/// Uživatelská nastavení uložená lokálně na zařízení.
class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.system,
    this.useLbs = false,
    this.defaultRestSeconds = 90,
    this.morningReminderEnabled = false,
    this.morningReminderTime = '07:00',
    this.weeklyGoal = defaultWeeklyGoal,
  });

  /// Rozsah týdenního cíle (počet tréninků za týden).
  static const minWeeklyGoal = 1;
  static const maxWeeklyGoal = 7;
  static const defaultWeeklyGoal = 4;

  final AppThemeMode themeMode;
  final bool useLbs;
  final int defaultRestSeconds;
  final bool morningReminderEnabled;
  final String morningReminderTime;

  /// Kolik tréninků týdně uživatel považuje za splněný cíl.
  final int weeklyGoal;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    bool? useLbs,
    int? defaultRestSeconds,
    bool? morningReminderEnabled,
    String? morningReminderTime,
    int? weeklyGoal,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      useLbs: useLbs ?? this.useLbs,
      defaultRestSeconds: defaultRestSeconds ?? this.defaultRestSeconds,
      morningReminderEnabled:
          morningReminderEnabled ?? this.morningReminderEnabled,
      morningReminderTime: morningReminderTime ?? this.morningReminderTime,
      weeklyGoal: weeklyGoal ?? this.weeklyGoal,
    );
  }
}
