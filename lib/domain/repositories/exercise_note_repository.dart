/// Nejdelší poznámka ke cviku. Stejný limit hlídá databáze
/// (exercise_notes_note_length).
const exerciseNoteMaxLength = 1000;

/// Poznámky uživatele ke cvikům (jedna na cvik, napříč tréninky).
abstract class ExerciseNoteRepository {
  /// Všechny poznámky přihlášeného uživatele: ID cviku → text.
  Future<Map<String, String>> getNotes();

  /// Uloží poznámku ke cviku. Prázdný text (po oříznutí) poznámku smaže.
  Future<void> saveNote(String exerciseId, String note);
}
