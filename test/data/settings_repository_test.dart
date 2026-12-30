import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/data/repositories/settings_repository_impl.dart';
import 'package:gym_log/domain/entities/app_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SettingsRepositoryImpl> _repo(Map<String, Object> values) async {
  SharedPreferences.setMockInitialValues(values);
  return SettingsRepositoryImpl(await SharedPreferences.getInstance());
}

void main() {
  test('nová instalace má vzhled podle systému', () async {
    final settings = await (await _repo({})).getSettings();
    expect(settings.themeMode, AppThemeMode.system);
    expect(settings.defaultRestSeconds, 90);
    expect(settings.weeklyGoal, 4);
  });

  test('starší uložené isDarkMode se převede na pevný motiv', () async {
    final light = await (await _repo({
      'app_settings': '{"isDarkMode": false}',
    }))
        .getSettings();
    expect(light.themeMode, AppThemeMode.light);

    final dark = await (await _repo({
      'app_settings': '{"isDarkMode": true}',
    }))
        .getSettings();
    expect(dark.themeMode, AppThemeMode.dark);
  });

  test('uložení a načtení zachová všechny volby', () async {
    final repo = await _repo({});
    const saved = AppSettings(
      themeMode: AppThemeMode.light,
      useLbs: true,
      defaultRestSeconds: 120,
      morningReminderEnabled: true,
      morningReminderTime: '06:30',
      weeklyGoal: 6,
    );
    await repo.saveSettings(saved);
    final loaded = await repo.getSettings();
    expect(loaded.themeMode, AppThemeMode.light);
    expect(loaded.useLbs, isTrue);
    expect(loaded.defaultRestSeconds, 120);
    expect(loaded.morningReminderEnabled, isTrue);
    expect(loaded.morningReminderTime, '06:30');
    expect(loaded.weeklyGoal, 6);
  });

  test('týdenní cíl mimo rozsah se ořízne na 1–7', () async {
    final high = await (await _repo({
      'app_settings': '{"weeklyGoal": 12}',
    }))
        .getSettings();
    expect(high.weeklyGoal, AppSettings.maxWeeklyGoal);

    final low = await (await _repo({
      'app_settings': '{"weeklyGoal": 0}',
    }))
        .getSettings();
    expect(low.weeklyGoal, AppSettings.minWeeklyGoal);
  });

  test('poškozená data neshodí aplikaci', () async {
    final settings =
        await (await _repo({'app_settings': 'not json'})).getSettings();
    expect(settings.themeMode, AppThemeMode.system);
  });
}
