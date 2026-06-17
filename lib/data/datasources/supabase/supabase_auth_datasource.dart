import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/failures.dart';
import '../../models/profile_model.dart';

/// Supabase authentication data source.
class SupabaseAuthDataSource {
  SupabaseAuthDataSource({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;
  User? get currentUser => _client.auth.currentUser;

  Future<void> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      await _client.auth.signInWithPassword(email: email, password: password);
    } on AuthException catch (e) {
      throw AuthFailure(e.message);
    }
  }

  Future<AuthResponse> signUpWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      return await _client.auth.signUp(email: email, password: password);
    } on AuthException catch (e) {
      throw AuthFailure(e.message);
    }
  }

  Future<void> signInWithMagicLink({required String email}) async {
    try {
      await _client.auth.signInWithOtp(email: email);
    } on AuthException catch (e) {
      throw AuthFailure(e.message);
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
        .select('duration_seconds, routine_name')
        .eq('user_id', userId)
        .not('finished_at', 'is', null);

    final list = sessions as List<dynamic>;
    var totalDuration = 0;
    final exerciseCounts = <String, int>{};

    for (final s in list) {
      totalDuration += (s['duration_seconds'] as int?) ?? 0;
      final name = s['routine_name'] as String? ?? '';
      exerciseCounts[name] = (exerciseCounts[name] ?? 0) + 1;
    }

    String? favorite;
    var maxCount = 0;
    exerciseCounts.forEach((name, count) {
      if (count > maxCount) {
        maxCount = count;
        favorite = name;
      }
    });

    return {
      'totalWorkouts': list.length,
      'totalDurationSeconds': totalDuration,
      'favoriteExerciseName': favorite,
    };
  }
}
