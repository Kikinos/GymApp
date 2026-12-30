import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_log/app/gym_log_app.dart';
import 'package:gym_log/app/missing_config_app.dart';
import 'package:gym_log/core/config/app_config.dart';
import 'package:gym_log/core/services/notification_service.dart';
import 'package:gym_log/data/datasources/local/local_db.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeDateFormatting('cs');
  await AppConfig.load();

  // Bez adresy a klíče Supabase by aplikace spadla na první obrazovce.
  // Místo toho řekne, co chybí.
  if (!AppConfig.isComplete) {
    runApp(const MissingConfigApp());
    return;
  }

  // publishableKey je nový název pro anonKey; anon klíč funguje i v něm.
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseAnonKey,
  );
  await initLocalDb();

  // Uživatel zůstává přihlášený, dokud se sám neodhlásí. Rozpracovaný
  // trénink tak přežije i ukončení aplikace systémem a aplikace funguje
  // bez signálu; koncept je navíc vázaný na účet (WorkoutRepository).

  // O povolení notifikací se žádá až při prvním tréninku nebo zapnutí
  // připomínky, ne hned po spuštění.
  try {
    await NotificationService().initialize();
  } catch (_) {
    // Notifikace jsou volitelné (web, některé linuxové desktopy).
  }

  runApp(
    const ProviderScope(
      child: GymLogApp(),
    ),
  );
}
