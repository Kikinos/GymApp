import 'dart:developer' as developer;

import 'package:gym_log/core/errors/auth_error_messages.dart';
import 'package:gym_log/core/errors/failures.dart';
import 'package:gym_log/data/models/profile_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase authentication data source.
class SupabaseAuthDataSource {
  SupabaseAuthDataSource({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;
  User? get currentUser => _client.auth.currentUser;

  /// Spustí [action] a technické chyby převede na [Failure] s českou hláškou.
  ///
  /// Supabase balí i výpadky sítě do `AuthException`, takže se nestačí
  /// spolehnout na typ výjimky — rozhoduje se podle textu.
  Future<T> _guard<T>(String operation, Future<T> Function() action) async {
    try {
      return await action();
    } on AuthException catch (e, st) {
      developer.log('$operation failed', error: e, stackTrace: st);
      final message = czechAuthMessage(
        e.message,
        statusCode: int.tryParse(e.statusCode ?? ''),
        code: e.code,
        weakPasswordReasons:
            e is AuthWeakPasswordException ? e.reasons : const [],
      );
      throw isNetworkErrorMessage(e.message)
          ? OfflineFailure(message)
          : AuthFailure(message);
    } on Failure {
      rethrow;
    } catch (e, st) {
      developer.log('$operation failed', error: e, stackTrace: st);
      final raw = e.toString();
      throw isNetworkErrorMessage(raw)
          ? OfflineFailure(czechAuthMessage(raw))
          : AuthFailure(czechAuthMessage(raw));
    }
  }

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    await _guard(
      'signInWithEmail',
      () => _client.auth.signInWithPassword(email: email, password: password),
    );
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    return _guard(
      'signUpWithEmail',
      () => _client.auth.signUp(email: email, password: password),
    );
  }

  /// Smaže účet na serveru (RPC delete_account) a pak relaci ukončí jen
  /// lokálně — na serveru už uživatel neexistuje.
  Future<void> deleteAccount() async {
    await _guard('deleteAccount', () => _client.rpc<void>('delete_account'));
    try {
      await _client.auth.signOut();
    } catch (_) {
      // Relace smazaného účtu je neplatná; lokální úklid proběhl.
    }
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }
}

/// Supabase profile data source.
class SupabaseProfileDataSource {
  SupabaseProfileDataSource({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<ProfileModel?> getProfile(String userId) async {
    final data =
        await _client.from('profiles').select().eq('id', userId).maybeSingle();
    if (data == null) return null;
    return ProfileModel.fromJson(data);
  }

  /// Nastaví uživatelské jméno.
  ///
  /// Obsazenost se předem nezjišťuje — hlídá ji unikátní index
  /// `profiles_username_lower_key` (bez ohledu na velikost písmen).
  /// Obsazené jméno databáze odmítne chybou 23505, která se tu převede
  /// na [ValidationFailure] s hláškou pro uživatele. Kontrola a uložení
  /// jsou tak jeden krok a dva souběžní uživatelé nedostanou stejné jméno.
  Future<ProfileModel> updateUsername({
    required String userId,
    required String username,
  }) async {
    try {
      final existing = await getProfile(userId);

      if (existing == null) {
        final data = await _client
            .from('profiles')
            .insert({'id': userId, 'username': username})
            .select()
            .single();
        return ProfileModel.fromJson(data);
      }

      final data = await _client
          .from('profiles')
          .update({'username': username})
          .eq('id', userId)
          .select()
          .single();
      return ProfileModel.fromJson(data);
    } on PostgrestException catch (e) {
      if (isUsernameTakenError(e.code, e.message)) {
        throw const ValidationFailure(usernameTakenMessage);
      }
      rethrow;
    }
  }

  static const usernameTakenMessage = 'Toto jméno je již obsazeno.';

  /// Porušení unikátnosti právě u jména — ne třeba primárního klíče.
  static bool isUsernameTakenError(String? code, String message) =>
      code == '23505' && message.contains('username');

  /// Souhrnné statistiky přihlášeného uživatele.
  ///
  /// Sčítá je databáze (RPC `get_profile_stats`) — dřív se kvůli součtu
  /// stahovaly všechny tréninky a kvůli počtu všechny rekordy.
  Future<Map<String, dynamic>> getProfileStats() async {
    final rows = await _client.rpc<List<dynamic>>('get_profile_stats');
    if (rows.isEmpty) return const {};
    return rows.first as Map<String, dynamic>;
  }
}
