import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:gym_log/core/utils/calendar_grid.dart';
import 'package:gym_log/domain/entities/workout_session.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/providers/settings_provider.dart';

/// Pojistka pro jeden měsíc kalendáře. Běžně jde o desítky tréninků;
/// databáze navíc dovolí nejvýš 5000 tréninků na účet.
const _monthLimit = 300;

/// Tréninky přihlášeného uživatele začaté v měsíci `month` (místní čas),
/// od nejnovějšího. Klíčem je první den měsíce (viz `monthOf`).
///
/// Po dokončení tréninku se zneplatní celá rodina (`ref.invalidate`).
final historyMonthProvider = FutureProvider.autoDispose
    .family<List<WorkoutSession>, DateTime>((ref, month) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const [];
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getWorkoutHistory(
    user.id,
    from: month,
    to: addMonths(month, 1),
    limit: _monthLimit,
  );
});

/// Kolik osobních rekordů drží jednotlivé tréninky (ID tréninku → počet).
///
/// Rekord cviku je jen jeden (`personal_records`), takže při překonání se
/// přesune do novějšího tréninku. Odznak tedy říká, kolik rekordů padlo
/// v tréninku a dosud platí.
final recordCountBySessionProvider =
    FutureProvider<Map<String, int>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const {};
  final repo = await ref.watch(workoutRepositoryProvider.future);
  final records = await repo.getPersonalRecords(user.id);
  final counts = <String, int>{};
  for (final record in records) {
    final sessionId = record.sessionId;
    if (sessionId == null) continue;
    counts[sessionId] = (counts[sessionId] ?? 0) + 1;
  }
  return counts;
});

/// Last workout provider.
final lastWorkoutProvider = FutureProvider<WorkoutSession?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getLastWorkout(user.id);
});

/// Workouts this week provider.
final workoutsThisWeekProvider =
    FutureProvider<List<WorkoutSession>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getWorkoutsThisWeek(user.id);
});

/// Personal records provider.
/// Osobní rekordy, které drží daný trénink, podle ID cviku.
///
/// Rekord je vždy nejlepší série cviku vůbec; když ho pozdější trénink
/// překoná, přejde k němu — stejně jako odznak PR v historii.
final sessionRecordsProvider = FutureProvider.autoDispose
    .family<Map<String, PersonalRecord>, String>((ref, sessionId) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const {};
  final repo = await ref.watch(workoutRepositoryProvider.future);
  final records = await repo.getPersonalRecords(user.id);
  return {
    for (final record in records)
      if (record.sessionId == sessionId) record.exerciseId: record,
  };
});

final personalRecordsProvider =
    FutureProvider<List<PersonalRecord>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getPersonalRecords(user.id, limit: 10);
});

/// Celkový počet osobních rekordů.
///
/// [personalRecordsProvider] načítá jen 10 posledních, takže jeho délka
/// není skutečný počet. Počet spočítá databáze spolu se statistikami.
final personalRecordCountProvider = FutureProvider<int>((ref) async {
  final stats = await ref.watch(profileStatsProvider.future);
  return stats.personalRecordCount;
});

/// Session detail provider.
final sessionDetailProvider =
    FutureProvider.family<WorkoutSession?, String>((ref, id) async {
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getSessionById(id);
});

/// Cviky uloženého tréninku i se sériemi.
final workoutExercisesProvider =
    FutureProvider.family<List<WorkoutExercise>, String>(
  (ref, sessionId) async {
    final repo = await ref.watch(workoutRepositoryProvider.future);
    return repo.getWorkoutExercises(sessionId);
  },
);

/// Tréninky s cvikem v daném měsíci kalendáře, od nejnovějšího.
final exerciseHistoryMonthProvider = FutureProvider.autoDispose
    .family<List<ExerciseHistoryEntry>, ({String exerciseId, DateTime month})>(
        (ref, key) async {
  // Sleduje uživatele, aby se po přepnutí účtu načetl znovu.
  ref.watch(currentUserProvider);
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getExerciseHistory(
    key.exerciseId,
    from: key.month,
    to: addMonths(key.month, 1),
    limit: _monthLimit,
  );
});

/// Posledních až 100 tréninků cviku pro graf progrese (jeden dotaz,
/// nezávisle na měsíci v kalendáři pod grafem).
final exerciseProgressProvider = FutureProvider.autoDispose
    .family<List<ExerciseHistoryEntry>, String>((ref, exerciseId) async {
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getExerciseHistory(exerciseId, limit: 100);
});
