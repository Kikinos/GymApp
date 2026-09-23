import 'package:shared_preferences/shared_preferences.dart';

/// Whether the last successful sign-in should survive the next app start.
class SessionPreference {
  static const _key = 'stay_signed_in';

  static Future<bool> isStaySignedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_key) ?? false;
  }

  static Future<void> setStaySignedIn(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key, value);
  }
}
