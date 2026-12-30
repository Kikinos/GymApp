import 'package:gym_log/data/models/routine_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Supabase routine CRUD data source.
class SupabaseRoutineDataSource {
  SupabaseRoutineDataSource({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  /// Rutina i s cviky a jejich plánovanými sériemi (vnořený select přes
  /// cizí klíče routine_exercises → routine_exercise_sets).
  static const _select = '*, routine_exercises(*, routine_exercise_sets(*))';

  Future<List<RoutineModel>> getRoutines(String userId) async {
    final data = await _client
        .from('routines')
        .select(_select)
        .eq('user_id', userId)
        .order('updated_at', ascending: false);

    return (data as List<dynamic>)
        .map((e) => RoutineModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<RoutineModel?> getRoutineById(String id) async {
    final data = await _client
        .from('routines')
        .select(_select)
        .eq('id', id)
        .maybeSingle();
    if (data == null) return null;
    return RoutineModel.fromJson(data);
  }

  /// Založí nebo přepíše rutinu i s cviky a sériemi v jedné transakci.
  ///
  /// Dřív šlo o UPDATE + DELETE + INSERT zvlášť — při výpadku sítě mezi
  /// nimi zůstala na serveru rutina bez cviků. RPC `save_routine` uloží
  /// buď všechno, nebo nic. Série cviku se posílají jako pole `sets`,
  /// funkce je rozepíše do tabulky `routine_exercise_sets`.
  Future<RoutineModel> saveRoutine(RoutineModel routine) async {
    await _client.rpc<dynamic>(
      'save_routine',
      params: {
        'p_routine': {
          'id': routine.id,
          'name': routine.name,
          'created_at': routine.createdAt.toUtc().toIso8601String(),
        },
        'p_exercises': routine.exercises.map((e) => e.toJson()).toList(),
      },
    );

    final saved = await getRoutineById(routine.id);
    return saved ?? routine;
  }

  Future<void> deleteRoutine(String id) async {
    await _client.from('routines').delete().eq('id', id);
  }
}
