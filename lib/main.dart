import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/gym_log_app.dart';
import 'core/services/notification_service.dart';
import 'core/services/session_preference.dart';
import 'data/datasources/local/local_db.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeDateFormatting('cs');
  await dotenv.load();

  final supabaseUrl = dotenv.env['SUPABASE_URL'] ?? '';
  final supabaseKey = dotenv.env['SUPABASE_ANON_KEY'] ?? '';

  if (supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseKey);
    final staySignedIn = await SessionPreference.isStaySignedIn();
    if (!staySignedIn) {
      await Supabase.instance.client.auth.signOut(scope: SignOutScope.local);
    }
  }

  await initLocalDb();

  final notificationService = NotificationService();
  try {
    await notificationService.initialize();
    await notificationService.requestPermissions();
  } catch (_) {
    // Notifications are optional (web / some Linux desktops).
  }

  runApp(
    const ProviderScope(
      child: GymLogApp(),
    ),
  );
}
