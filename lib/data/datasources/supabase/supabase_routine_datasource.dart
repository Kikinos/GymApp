import 'package:supabase_flutter/supabase_flutter.dart';

import '../../models/routine_model.dart';

/// Supabase routine CRUD data source.
class SupabaseRoutineDataSource {
  SupabaseRoutineDataSource({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<RoutineModel>> getRoutines(String userId) async {
    final data = await _client
        .from('routines')
        .select('*, routine_exercises(*)')
        .eq('user_id', userId)
        .order('updated_at', ascending: false);

    return (data as List<dynamic>)
        .map((e) => RoutineModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<RoutineModel?> getRoutineById(String id) async {
    final data = await _client
        .from('routines')
        .select('*, routine_exercises(*)')
        .eq('id', id)
        .maybeSingle();
    if (data == null) return null;
    return RoutineModel.fromJson(data);
  }

  Future<RoutineModel> createRoutine(RoutineModel routine) async {
    final routineData = routine.toJson()
      ..remove('routine_exercises');

    final inserted = await _client
        .from('routines')
        .insert(routineData)
        .select()
        .single();

    final routineId = inserted['id'] as String;
    if (routine.exercises.isNotEmpty) {
      final exercises = routine.exercises
          .map((e) => e.toJson()..['routine_id'] = routineId)
          .toList();
      try {
        await _client.from('routine_exercises').insert(exercises);
      } catch (e) {
        await _client.from('routines').delete().eq('id', routineId);
        rethrow;
      }
    }

    final created = await getRoutineById(routineId);
    if (created == null) return routine;
    return created;
  }

  Future<RoutineModel> updateRoutine(RoutineModel routine) async {
    final routineData = routine.toJson()
      ..remove('routine_exercises');

    await _client
        .from('routines')
        .update(routineData)
        .eq('id', routine.id);

    await _client
        .from('routine_exercises')
        .delete()
        .eq('routine_id', routine.id);

    if (routine.exercises.isNotEmpty) {
      final exercises = routine.exercises
          .map((e) => e.toJson()..['routine_id'] = routine.id)
          .toList();
      await _client.from('routine_exercises').insert(exercises);
    }

    final updated = await getRoutineById(routine.id);
    if (updated == null) return routine;
    return updated;
  }

  Future<void> deleteRoutine(String id) async {
    await _client.from('routines').delete().eq('id', id);
  }
}
