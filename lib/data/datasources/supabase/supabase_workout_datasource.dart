import 'package:gym_log/data/models/workout_session_model.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase workout session data source.
///
/// Pozor: `order()` v postgrest-dart řadí bez `ascending: true` sestupně.
class SupabaseWorkoutDataSource {
  SupabaseWorkoutDataSource({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// Vnořený počet sérií pro [WorkoutSessionModel.setCount].
  static const _sessionWithSetCount =
      '*, workout_exercises(logged_sets(count))';

  /// Uloží dokončený trénink i s cviky a sériemi v jedné transakci.
  ///
  /// RPC `finish_workout` session v případě potřeby založí, takže projde
  /// i trénink spuštěný offline. Při opakovaném volání nic nezdvojí.
  Future<WorkoutSessionModel> finishSession({
    required WorkoutSessionModel session,
    required List<WorkoutExercise> exercises,
  }) async {
    final data = await _client.rpc<Map<String, dynamic>>(
      'finish_workout',
      params: {
        'p_session': session.toJson(),
        'p_exercises': exercises.map(WorkoutExerciseModel.toRpcJson).toList(),
      },
    );
    return WorkoutSessionModel.fromJson(data);
  }

  /// Tréninky od nejnovějšího. S [limit] jen jedna stránka od [offset],
  /// s [from] a [to] jen tréninky začaté v intervalu [from, to).
  Future<List<WorkoutSessionModel>> getHistory(
    String userId, {
    int? limit,
    int offset = 0,
    DateTime? from,
    DateTime? to,
  }) async {
    var filter = _client
        .from('workout_sessions')
        .select(_sessionWithSetCount)
        .eq('user_id', userId);
    if (from != null) {
      filter = filter.gte('started_at', from.toUtc().toIso8601String());
    }
    if (to != null) {
      filter = filter.lt('started_at', to.toUtc().toIso8601String());
    }
    // Každý uložený trénink je dokončený (finished_at NOT NULL).
    var query = filter.order('started_at', ascending: false);

    if (limit != null) {
      // Druhé řazení podle id: tréninky se stejným začátkem by jinak mohly
      // mezi stránkami přeskočit nebo se zopakovat.
      query =
          query.order('id', ascending: true).range(offset, offset + limit - 1);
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

  /// Cviky tréninku i se sériemi, v pořadí, v jakém se cvičily.
  Future<List<WorkoutExerciseModel>> getWorkoutExercises(
    String sessionId,
  ) async {
    final data = await _client
        .from('workout_exercises')
        .select('*, logged_sets(*)')
        .eq('session_id', sessionId)
        .order('position', ascending: true)
        .order('set_number', ascending: true, referencedTable: 'logged_sets');

    return (data as List<dynamic>)
        .map((e) => WorkoutExerciseModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Historie cviku přihlášeného uživatele, od nejnovějšího tréninku.
  ///
  /// Cizí tréninky odfiltruje RLS. `!inner` vyřadí řádky bez tréninku;
  /// řadí se podle sloupce vnořeného tréninku (vztah N:1).
  Future<List<ExerciseHistoryEntryModel>> getExerciseHistory(
    String exerciseId, {
    required int limit,
    required int offset,
    DateTime? from,
    DateTime? to,
  }) async {
    var filter = _client
        .from('workout_exercises')
        .select(
          'id, session_id, position, exercise_id, exercise_name, '
          'workout_sessions!inner(routine_name, started_at), logged_sets(*)',
        )
        .eq('exercise_id', exerciseId);
    // Díky !inner filtr na tréninku vyřadí i řádky cviku, ne jen vnořený
    // objekt.
    if (from != null) {
      filter = filter.gte(
        'workout_sessions.started_at',
        from.toUtc().toIso8601String(),
      );
    }
    if (to != null) {
      filter = filter.lt(
        'workout_sessions.started_at',
        to.toUtc().toIso8601String(),
      );
    }
    final data = await filter
        .order('workout_sessions(started_at)', ascending: false)
        .order('position', ascending: true)
        .order('set_number', ascending: true, referencedTable: 'logged_sets')
        .range(offset, offset + limit - 1);

    return (data as List<dynamic>)
        .map(
          (e) => ExerciseHistoryEntryModel.fromJson(e as Map<String, dynamic>),
        )
        .toList();
  }

  Future<WorkoutSessionModel?> getLastWorkout(String userId) async {
    final list = await getHistory(userId, limit: 1);
    return list.isEmpty ? null : list.first;
  }

  Future<List<WorkoutSessionModel>> getWorkoutsThisWeek(String userId) async {
    // Z kalendářních složek, ne odečtením 24h násobků: v týdnu se změnou
    // času by odečet skončil o hodinu vedle a pondělí by vypadlo.
    final now = DateTime.now();
    final startOfWeek =
        DateTime(now.year, now.month, now.day - (now.weekday - 1));

    final data = await _client
        .from('workout_sessions')
        .select(_sessionWithSetCount)
        .eq('user_id', userId)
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
