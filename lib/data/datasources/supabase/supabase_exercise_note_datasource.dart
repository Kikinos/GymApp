import 'package:supabase_flutter/supabase_flutter.dart';

/// Tabulka `exercise_notes`: poznámka uživatele ke cviku.
///
/// Řádky cizích uživatelů odfiltruje RLS; `user_id` se posílá kvůli
/// primárnímu klíči a kontrole politik.
class SupabaseExerciseNoteDataSource {
  SupabaseExerciseNoteDataSource({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('Not signed in');
    return id;
  }

  Future<Map<String, String>> getNotes() async {
    final data = await _client
        .from('exercise_notes')
        .select('exercise_id, note')
        .eq('user_id', _userId);
    return {
      for (final row in data as List<dynamic>)
        (row as Map<String, dynamic>)['exercise_id'] as String:
            row['note'] as String,
    };
  }

  Future<void> upsertNote(String exerciseId, String note) async {
    await _client.from('exercise_notes').upsert({
      'user_id': _userId,
      'exercise_id': exerciseId,
      'note': note,
    });
  }

  Future<void> deleteNote(String exerciseId) async {
    await _client
        .from('exercise_notes')
        .delete()
        .eq('user_id', _userId)
        .eq('exercise_id', exerciseId);
  }
}
