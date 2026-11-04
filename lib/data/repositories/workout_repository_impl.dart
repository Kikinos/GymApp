import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/active_workout.dart';
import '../../domain/entities/workout_session.dart';
import '../../domain/repositories/workout_repository.dart';
import '../datasources/local/isar_local_datasource.dart';
import '../datasources/supabase/supabase_workout_datasource.dart';
import '../models/workout_session_model.dart';

/// Workout repository implementation.
class WorkoutRepositoryImpl implements WorkoutRepository {
  WorkoutRepositoryImpl({
    required SupabaseWorkoutDataSource remote,
    required IsarLocalDataSource local,
    SupabaseClient? client,
  })  : _remote = remote,
        _local = local,
        _client = client ?? Supabase.instance.client;

  final SupabaseWorkoutDataSource _remote;
  final IsarLocalDataSource _local;
  final SupabaseClient _client;
  final _uuid = const Uuid();

  String get _userId => _client.auth.currentUser?.id ?? '';

  @override
  Future<WorkoutSession> startWorkout({
    required String userId,
    required String routineId,
    required String routineName,
    required List<ActiveExercise> exercises,
  }) async {
    // Session vzniká jen lokálně. Na server se zapíše až při dokončení
    // (RPC finish_workout ji založí), takže start funguje i offline
    // a zahozené tréninky nenechávají v databázi rozpracované řádky.
    return WorkoutSession(
      id: _uuid.v4(),
      userId: userId,
      routineId: routineId,
      routineName: routineName,
      startedAt: DateTime.now(),
    );
  }

  @override
  Future<WorkoutSession> finishWorkout({
    required WorkoutSession session,
    required List<LoggedSet> sets,
  }) async {
    final finished = WorkoutSessionModel(
      id: session.id,
      userId: session.userId.isNotEmpty ? session.userId : _userId,
      routineId: session.routineId,
      routineName: session.routineName,
      startedAt: session.startedAt,
      finishedAt: session.finishedAt ?? DateTime.now(),
      durationSeconds: session.durationSeconds,
      notes: session.notes,
    );

    // Každá zalogovaná série dostane vlastní nové ID.
    //
    // ID z běžícího tréninku pochází z plánu rutiny a je napříč tréninky
    // stejné — kdyby se použilo, druhý trénink té samé rutiny by skončil
    // na duplicitním primárním klíči v logged_sets a neuložil by se.
    final setModels = sets
        .map((s) => LoggedSetModel.fromEntity(
              s.copyWith(
                id: _uuid.v4(),
                sessionId: session.id,
              ),
            ))
        .toList();

    final result = await _remote.finishSession(
      session: finished,
      sets: setModels,
    );
    await clearDraft();
    return result.toEntity();
  }

  @override
  Future<List<WorkoutSession>> getWorkoutHistory(
    String userId, {
    int? limit,
  }) async {
    final list = await _remote.getHistory(userId, limit: limit);
    return list.map((m) => m.toEntity()).toList();
  }

  @override
  Future<WorkoutSession?> getSessionById(String id) async {
    final model = await _remote.getSessionById(id);
    return model?.toEntity();
  }

  @override
  Future<List<LoggedSet>> getLoggedSets(String sessionId) async {
    final list = await _remote.getLoggedSets(sessionId);
    return list.map((m) => m.toEntity()).toList();
  }

  @override
  Future<WorkoutSession?> getLastWorkout(String userId) async {
    final model = await _remote.getLastWorkout(userId);
    return model?.toEntity();
  }

  @override
  Future<List<WorkoutSession>> getWorkoutsThisWeek(String userId) async {
    final list = await _remote.getWorkoutsThisWeek(userId);
    return list.map((m) => m.toEntity()).toList();
  }

  @override
  Future<void> saveDraft(ActiveWorkoutDraft draft) async {
    final json = _serializeDraft(draft);
    await _local.saveDraft(json);
  }

  @override
  Future<ActiveWorkoutDraft?> getDraft() async {
    final entity = await _local.getDraft();
    if (entity == null) return null;
    return _deserializeDraft(entity.stateJson);
  }

  @override
  Future<void> clearDraft() => _local.clearDraft();

  @override
  Future<List<PersonalRecord>> getPersonalRecords(
    String userId, {
    int? limit,
  }) async {
    final list = await _remote.getPersonalRecords(userId, limit: limit);
    return list.map((m) => m.toEntity()).toList();
  }

  @override
  Future<PersonalRecord?> getPersonalRecord(
    String userId,
    String exerciseId,
  ) async {
    final model = await _remote.getPersonalRecord(userId, exerciseId);
    return model?.toEntity();
  }

  String _serializeDraft(ActiveWorkoutDraft draft) {
    final state = draft.state;
    return jsonEncode({
      'savedAt': draft.savedAt.toIso8601String(),
      'state': {
        'sessionId': state.sessionId,
        'routineId': state.routineId,
        'routineName': state.routineName,
        'startedAt': state.startedAt.toIso8601String(),
        'elapsedSeconds': state.elapsedSeconds,
        'currentExerciseIndex': state.currentExerciseIndex,
        'restTimer': {
          'secondsLeft': state.restTimer.secondsLeft,
          'isRunning': state.restTimer.isRunning,
          'defaultDuration': state.restTimer.defaultDuration,
        },
        'newPrSetIds': state.newPrSetIds.toList(),
        'exercises': state.exercises
            .map((e) => {
                  'exerciseId': e.exerciseId,
                  'exerciseName': e.exerciseName,
                  'exerciseGifUrl': e.exerciseGifUrl,
                  'isExpanded': e.isExpanded,
                  'sets': e.sets
                      .map((s) => {
                            'id': s.id,
                            'setNumber': s.setNumber,
                            'reps': s.reps,
                            'weight': s.weight,
                            'isCompleted': s.isCompleted,
                            'completedAt': s.completedAt?.toIso8601String(),
                            'previousBest': s.previousBest,
                            'isNewPr': s.isNewPr,
                          })
                      .toList(),
                })
            .toList(),
      },
    });
  }

  ActiveWorkoutDraft? _deserializeDraft(String json) {
    try {
      final data = jsonDecode(json) as Map<String, dynamic>;
      final stateData = data['state'] as Map<String, dynamic>;
      final restData = stateData['restTimer'] as Map<String, dynamic>? ?? {};

      final exercises =
          (stateData['exercises'] as List<dynamic>? ?? []).map((e) {
        final ex = e as Map<String, dynamic>;
        return ActiveExercise(
          exerciseId: ex['exerciseId'] as String,
          exerciseName: ex['exerciseName'] as String,
          exerciseGifUrl: ex['exerciseGifUrl'] as String?,
          isExpanded: ex['isExpanded'] as bool? ?? true,
          sets: (ex['sets'] as List<dynamic>? ?? []).map((s) {
            final set = s as Map<String, dynamic>;
            return ActiveSet(
              id: set['id'] as String,
              setNumber: set['setNumber'] as int,
              reps: set['reps'] as int,
              weight: (set['weight'] as num?)?.toDouble(),
              isCompleted: set['isCompleted'] as bool? ?? false,
              completedAt: DateTime.tryParse(
                set['completedAt'] as String? ?? '',
              ),
              previousBest: set['previousBest'] as String?,
              isNewPr: set['isNewPr'] as bool? ?? false,
            );
          }).toList(),
        );
      }).toList();

      final state = ActiveWorkoutState(
        sessionId: stateData['sessionId'] as String,
        routineId: stateData['routineId'] as String,
        routineName: stateData['routineName'] as String,
        startedAt: DateTime.parse(stateData['startedAt'] as String),
        elapsedSeconds: stateData['elapsedSeconds'] as int? ?? 0,
        currentExerciseIndex: stateData['currentExerciseIndex'] as int? ?? 0,
        newPrSetIds: (stateData['newPrSetIds'] as List<dynamic>? ?? [])
            .map((e) => e as String)
            .toSet(),
        restTimer: RestTimerState(
          secondsLeft: restData['secondsLeft'] as int? ?? 0,
          isRunning: restData['isRunning'] as bool? ?? false,
          defaultDuration: restData['defaultDuration'] as int? ?? 90,
        ),
        exercises: exercises,
      );

      return ActiveWorkoutDraft(
        state: state,
        savedAt: DateTime.parse(data['savedAt'] as String),
      );
    } catch (_) {
      return null;
    }
  }
}
