import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/workout_session_model.dart';

/// Supabase workout session data source.
class SupabaseWorkoutDataSource {
  SupabaseWorkoutDataSource({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<WorkoutSessionModel> createSession(WorkoutSessionModel session) async {
    final data = await _client
        .from('workout_sessions')
        .insert(session.toJson())
        .select()
        .single();
    return WorkoutSessionModel.fromJson(data);
  }

  Future<WorkoutSessionModel> finishSession({
    required WorkoutSessionModel session,
    required List<LoggedSetModel> sets,
  }) async {
    final updateData = {
      'finished_at': session.finishedAt?.toUtc().toIso8601String(),
      'duration_seconds': session.durationSeconds,
      'notes': session.notes,
    };

    final data = await _client
        .from('workout_sessions')
        .update(updateData)
        .eq('id', session.id)
        .select()
        .single();

    if (sets.isNotEmpty) {
      await _client.from('logged_sets').insert(
            sets.map((s) => s.toJson()).toList(),
          );
    }

    return WorkoutSessionModel.fromJson(data);
  }

  Future<List<WorkoutSessionModel>> getHistory(
    String userId, {
    int? limit,
  }) async {
    var query = _client
        .from('workout_sessions')
        .select('*, logged_sets(count)')
        .eq('user_id', userId)
        .not('finished_at', 'is', null)
        .order('started_at', ascending: false);

    if (limit != null) {
      query = query.limit(limit);
    }

    final data = await query;
    return (data as List<dynamic>)
        .map((e) => WorkoutSessionModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<WorkoutSessionModel?> getSessionById(String id) async {
    final data = await _client
        .from('workout_sessions')
        .select()
        .eq('id', id)
        .maybeSingle();
    if (data == null) return null;
    return WorkoutSessionModel.fromJson(data);
  }

  Future<List<LoggedSetModel>> getLoggedSets(String sessionId) async {
    final data = await _client
        .from('logged_sets')
        .select()
        .eq('session_id', sessionId)
        .order('set_number');

    return (data as List<dynamic>)
        .map((e) => LoggedSetModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<WorkoutSessionModel?> getLastWorkout(String userId) async {
    final list = await getHistory(userId, limit: 1);
    return list.isEmpty ? null : list.first;
  }

  Future<List<WorkoutSessionModel>> getWorkoutsThisWeek(String userId) async {
    final now = DateTime.now();
    final weekStart = now.subtract(Duration(days: now.weekday - 1));
    final startOfWeek = DateTime(weekStart.year, weekStart.month, weekStart.day);

    // logged_sets(count) doplní počet sérií, jinak by setCount byl vždy 0.
    final data = await _client
        .from('workout_sessions')
        .select('*, logged_sets(count)')
        .eq('user_id', userId)
        .not('finished_at', 'is', null)
        .gte('started_at', startOfWeek.toUtc().toIso8601String());

    return (data as List<dynamic>)
        .map((e) => WorkoutSessionModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<PersonalRecordModel>> getPersonalRecords(
    String userId, {
    int? limit,
  }) async {
    var query = _client
        .from('personal_records')
        .select()
        .eq('user_id', userId)
        .order('achieved_at', ascending: false);

    if (limit != null) {
      query = query.limit(limit);
    }

    final data = await query;
    return (data as List<dynamic>)
        .map((e) => PersonalRecordModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<PersonalRecordModel?> getPersonalRecord(
    String userId,
    String exerciseId,
  ) async {
    final data = await _client
        .from('personal_records')
        .select()
        .eq('user_id', userId)
        .eq('exercise_id', exerciseId)
        .maybeSingle();
    if (data == null) return null;
    return PersonalRecordModel.fromJson(data);
  }
}
