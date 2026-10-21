import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/exercise.dart';
import '../../domain/entities/workout_session.dart';
import 'dependency_providers.dart';

/// Workout history provider.
final workoutHistoryProvider = FutureProvider<List<WorkoutSession>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getWorkoutHistory(user.id);
});

/// Last workout provider.
final lastWorkoutProvider = FutureProvider<WorkoutSession?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getLastWorkout(user.id);
});

/// Workouts this week provider.
final workoutsThisWeekProvider = FutureProvider<List<WorkoutSession>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getWorkoutsThisWeek(user.id);
});

/// Personal records provider.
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
/// není skutečný počet.
final personalRecordCountProvider = FutureProvider<int>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return 0;
  final repo = await ref.watch(workoutRepositoryProvider.future);
  final records = await repo.getPersonalRecords(user.id);
  return records.length;
});

/// Session detail provider.
final sessionDetailProvider =
    FutureProvider.family<WorkoutSession?, String>((ref, id) async {
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getSessionById(id);
});

/// Logged sets for session.
final loggedSetsProvider =
    FutureProvider.family<List<LoggedSet>, String>((ref, sessionId) async {
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return repo.getLoggedSets(sessionId);
});
