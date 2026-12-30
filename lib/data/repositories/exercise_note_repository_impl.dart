import 'package:gym_log/data/datasources/supabase/supabase_exercise_note_datasource.dart';
import 'package:gym_log/domain/repositories/exercise_note_repository.dart';

class ExerciseNoteRepositoryImpl implements ExerciseNoteRepository {
  ExerciseNoteRepositoryImpl(this._remote);

  final SupabaseExerciseNoteDataSource _remote;

  @override
  Future<Map<String, String>> getNotes() => _remote.getNotes();

  @override
  Future<void> saveNote(String exerciseId, String note) {
    final trimmed = note.trim();
    if (trimmed.isEmpty) return _remote.deleteNote(exerciseId);
    return _remote.upsertNote(
      exerciseId,
      trimmed.length > exerciseNoteMaxLength
          ? trimmed.substring(0, exerciseNoteMaxLength)
          : trimmed,
    );
  }
}
