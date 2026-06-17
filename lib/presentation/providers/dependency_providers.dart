import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/datasources/local/isar_local_datasource.dart';
import '../../data/datasources/local/isar_service.dart';
import '../../data/datasources/remote/exercise_db_datasource.dart';
import '../../data/datasources/supabase/supabase_auth_datasource.dart';
import '../../data/datasources/supabase/supabase_routine_datasource.dart';
import '../../data/datasources/supabase/supabase_workout_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../data/repositories/exercise_repository_impl.dart';
import '../../data/repositories/profile_repository_impl.dart';
import '../../data/repositories/routine_repository_impl.dart';
import '../../data/repositories/settings_repository_impl.dart';
import '../../data/repositories/workout_repository_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/repositories/exercise_repository.dart';
import '../../domain/repositories/profile_repository.dart';
import '../../domain/repositories/routine_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/repositories/workout_repository.dart';
import '../../domain/usecases/check_personal_record.dart';
import '../../domain/usecases/finish_workout.dart';
import '../../domain/usecases/save_workout_draft.dart';
import '../../domain/usecases/start_workout.dart';
import '../../core/services/notification_service.dart';

import '../../data/datasources/local/isar_service.dart';

// Core services
final isarProvider = FutureProvider<Isar>((ref) => IsarService.instance);

final sharedPreferencesProvider =
    FutureProvider<SharedPreferences>((ref) async {
  return SharedPreferences.getInstance();
});

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

// Data sources
final isarLocalDataSourceProvider = FutureProvider<IsarLocalDataSource>((ref) async {
  final isar = await ref.watch(isarProvider.future);
  return IsarLocalDataSource(isar);
});

final supabaseAuthDataSourceProvider = Provider<SupabaseAuthDataSource>((ref) {
  return SupabaseAuthDataSource();
});

final supabaseProfileDataSourceProvider =
    Provider<SupabaseProfileDataSource>((ref) {
  return SupabaseProfileDataSource();
});

final supabaseRoutineDataSourceProvider =
    Provider<SupabaseRoutineDataSource>((ref) {
  return SupabaseRoutineDataSource();
});

final supabaseWorkoutDataSourceProvider =
    Provider<SupabaseWorkoutDataSource>((ref) {
  return SupabaseWorkoutDataSource();
});

final exerciseDbDataSourceProvider =
    FutureProvider<ExerciseDbDataSource>((ref) async {
  final local = await ref.watch(isarLocalDataSourceProvider.future);
  return ExerciseDbDataSource(localDataSource: local);
});

// Repositories
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(ref.watch(supabaseAuthDataSourceProvider));
});

final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepositoryImpl(ref.watch(supabaseProfileDataSourceProvider));
});

final routineRepositoryProvider = FutureProvider<RoutineRepository>((ref) async {
  final local = await ref.watch(isarLocalDataSourceProvider.future);
  return RoutineRepositoryImpl(
    remote: ref.watch(supabaseRoutineDataSourceProvider),
    local: local,
  );
});

final workoutRepositoryProvider = FutureProvider<WorkoutRepository>((ref) async {
  final local = await ref.watch(isarLocalDataSourceProvider.future);
  return WorkoutRepositoryImpl(
    remote: ref.watch(supabaseWorkoutDataSourceProvider),
    local: local,
  );
});

final exerciseRepositoryProvider = FutureProvider<ExerciseRepository>((ref) async {
  final dataSource = await ref.watch(exerciseDbDataSourceProvider.future);
  return ExerciseRepositoryImpl(dataSource);
});

final settingsRepositoryProvider = FutureProvider<SettingsRepository>((ref) async {
  final prefs = await ref.watch(sharedPreferencesProvider.future);
  return SettingsRepositoryImpl(prefs);
});

// Use cases
final startWorkoutProvider = FutureProvider<StartWorkout>((ref) async {
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return StartWorkout(repo);
});

final finishWorkoutProvider = FutureProvider<FinishWorkout>((ref) async {
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return FinishWorkout(repo);
});

final saveWorkoutDraftProvider = FutureProvider<SaveWorkoutDraft>((ref) async {
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return SaveWorkoutDraft(repo);
});

final restoreWorkoutDraftProvider =
    FutureProvider<RestoreWorkoutDraft>((ref) async {
  final repo = await ref.watch(workoutRepositoryProvider.future);
  return RestoreWorkoutDraft(repo);
});

final checkPersonalRecordProvider = Provider<CheckPersonalRecord>((ref) {
  return const CheckPersonalRecord();
});

// Auth state
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(authRepositoryProvider).authStateChanges;
});

final currentUserProvider = Provider<User?>((ref) {
  final authAsync = ref.watch(authStateProvider);
  return authAsync.when(
    data: (state) => state.session?.user,
    loading: () => ref.read(authRepositoryProvider).currentUser,
    error: (_, __) => null,
  );
});

final isAuthenticatedProvider = Provider<bool>((ref) {
  return ref.watch(currentUserProvider) != null;
});
