import 'dart:developer' as developer;

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/auth_error_messages.dart';
import '../../../core/errors/failures.dart';
import '../../models/profile_model.dart';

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

  Future<void> signInWithMagicLink({required String email}) async {
    await _guard(
      'signInWithMagicLink',
      () => _client.auth.signInWithOtp(email: email),
    );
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
    final data = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();
    if (data == null) return null;
    return ProfileModel.fromJson(data);
  }

  Future<ProfileModel> updateUsername({
    required String userId,
    required String username,
  }) async {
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
  }

  Future<bool> isUsernameAvailable(
    String username, {
    required String userId,
  }) async {
    final result = await _client.rpc<bool>(
      'is_username_available',
      params: {
        'check_username': username,
        'for_user_id': userId,
      },
    );
    return result ?? false;
  }

  Future<Map<String, dynamic>> getProfileStats(String userId) async {
    final sessions = await _client
        .from('workout_sessions')
        .select('duration_seconds')
        .eq('user_id', userId)
        .not('finished_at', 'is', null);

    final list = sessions as List<dynamic>;
    var totalDuration = 0;

    for (final s in list) {
      totalDuration += (s['duration_seconds'] as int?) ?? 0;
    }

    return {
      'totalWorkouts': list.length,
      'totalDurationSeconds': totalDuration,
    };
  }
}
