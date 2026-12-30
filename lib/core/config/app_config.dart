import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Konfigurace aplikace: adresa a klíč Supabase, volitelný klíč ExerciseDB.
///
/// Přednost mají hodnoty předané při buildu
/// (`flutter build … --dart-define=SUPABASE_URL=…`), jinak se čtou ze
/// souboru `.env` přibaleného jako asset (vývoj, Docker).
///
/// Obojí je v hotové aplikaci čitelné — patří sem jen veřejné údaje.
/// Klíč Supabase je „publishable“ (anon): sám nic neotevře, přístup
/// k datům hlídá Row Level Security v databázi. Tajný service_role klíč
/// do aplikace nikdy nepatří.
abstract final class AppConfig {
  static const _urlDefine = String.fromEnvironment('SUPABASE_URL');
  static const _keyDefine = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const _exerciseDbKeyDefine =
      String.fromEnvironment('EXERCISEDB_API_KEY');

  /// Načte `.env`, pokud existuje. Bez něj stačí `--dart-define`.
  static Future<void> load() => dotenv.load(isOptional: true);

  static String get supabaseUrl =>
      _urlDefine.isNotEmpty ? _urlDefine : _env('SUPABASE_URL');

  static String get supabaseAnonKey =>
      _keyDefine.isNotEmpty ? _keyDefine : _env('SUPABASE_ANON_KEY');

  static String get exerciseDbApiKey => _exerciseDbKeyDefine.isNotEmpty
      ? _exerciseDbKeyDefine
      : _env('EXERCISEDB_API_KEY');

  /// Je vyplněné všechno, bez čeho se aplikace nepřipojí?
  static bool get isComplete =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static String _env(String name) =>
      dotenv.isInitialized ? (dotenv.env[name] ?? '') : '';
}
