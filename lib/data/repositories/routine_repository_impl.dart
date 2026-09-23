import 'dart:convert';
import 'dart:developer' as developer;

import 'package:uuid/uuid.dart';

import '../../domain/entities/routine.dart';
import '../../domain/repositories/routine_repository.dart';
import '../datasources/local/isar_local_datasource.dart';
import '../datasources/local/local_records.dart';
import '../datasources/supabase/supabase_routine_datasource.dart';
import '../models/routine_model.dart';

/// Routine repository with offline-first sync.
class RoutineRepositoryImpl implements RoutineRepository {
  RoutineRepositoryImpl({
    required SupabaseRoutineDataSource remote,
    required IsarLocalDataSource local,
  })  : _remote = remote,
        _local = local;

  final SupabaseRoutineDataSource _remote;
  final IsarLocalDataSource _local;
  final _uuid = const Uuid();

  @override
  Future<List<Routine>> getRoutines(String userId) async {
    try {
      final remote = await _remote.getRoutines(userId);
      final localList = await _local.getLocalRoutines(userId);
      final localById = {for (final l in localList) l.routineId: l};

      final result = <Routine>[];
      for (final r in remote) {
        final local = localById[r.id];
        final merged = _mergeWithPendingLocal(r, local);
        await _saveLocal(merged, pendingSync: local?.pendingSync ?? false);
        result.add(merged.toEntity());
      }

      for (final local in localList) {
        if (local.isDeleted || local.pendingSync == false) continue;
        if (result.any((r) => r.id == local.routineId)) continue;
        result.add(_localToEntity(local));
      }

      return result;
    } catch (e, st) {
      developer.log('getRoutines remote failed, using local', error: e, stackTrace: st);
      final local = await _local.getLocalRoutines(userId);
      return local.map(_localToEntity).toList();
    }
  }

  @override
  Future<Routine?> getRoutineById(String id) async {
    try {
      final remote = await _remote.getRoutineById(id);
      if (remote != null) {
        final local = await _local.getLocalRoutine(id);
        final merged = _mergeWithPendingLocal(remote, local);
        await _saveLocal(merged, pendingSync: local?.pendingSync ?? false);
        return merged.toEntity();
      }
    } catch (e, st) {
      developer.log('getRoutineById remote failed, using local', error: e, stackTrace: st);
      final local = await _local.getLocalRoutine(id);
      if (local != null) return _localToEntity(local);
    }
    return null;
  }

  @override
  Future<Routine> createRoutine(Routine routine) async {
    final id = routine.id.isEmpty ? _uuid.v4() : routine.id;
    final now = DateTime.now();
    final exercises = routine.exercises
        .asMap()
        .entries
        .map((e) => e.value.copyWith(
              id: e.value.id.isEmpty ? _uuid.v4() : e.value.id,
              orderIndex: e.key,
            ))
        .toList();

    final entity = routine.copyWith(
      id: id,
      createdAt: now,
      updatedAt: now,
      exercises: exercises,
    );
    final model = RoutineModel.fromEntity(entity);

    await _saveLocal(model, pendingSync: true);

    try {
      final created = await _remote.createRoutine(model);
      await _saveLocal(created, pendingSync: false);
      return created.toEntity();
    } catch (e, st) {
      developer.log('createRoutine remote failed, kept local copy', error: e, stackTrace: st);
      return entity;
    }
  }

  @override
  Future<Routine> updateRoutine(Routine routine) async {
    final entity = routine.copyWith(updatedAt: DateTime.now());
    final model = RoutineModel.fromEntity(entity);
    await _saveLocal(model, pendingSync: true);

    try {
      final updated = await _remote.updateRoutine(model);
      await _saveLocal(updated, pendingSync: false);
      return updated.toEntity();
    } catch (e, st) {
      developer.log('updateRoutine remote failed, kept local copy', error: e, stackTrace: st);
      return entity;
    }
  }

  @override
  Future<void> deleteRoutine(String id) async {
    final local = await _local.getLocalRoutine(id);
    if (local != null) {
      local.isDeleted = true;
      local.pendingSync = true;
      await _local.saveLocalRoutine(local);
    }
    try {
      await _remote.deleteRoutine(id);
      if (local != null) {
        await _local.markRoutineSynced(id);
      }
    } catch (_) {}
  }

  @override
  Future<void> syncPendingChanges(String userId) async {
    final pending = await _local.getPendingSyncRoutines();
    for (final local in pending) {
      if (local.isDeleted) {
        try {
          await _remote.deleteRoutine(local.routineId);
          await _local.markRoutineSynced(local.routineId);
        } catch (_) {}
      } else {
        final exercises = (jsonDecode(local.exercisesJson) as List<dynamic>)
            .map((e) => RoutineExerciseModel.fromJson(e as Map<String, dynamic>))
            .toList();
        final model = RoutineModel(
          id: local.routineId,
          userId: local.userId,
          name: local.name,
          description: local.description,
          createdAt: local.createdAt,
          updatedAt: local.updatedAt,
          exercises: exercises,
        );
        try {
          final existing = await _remote.getRoutineById(local.routineId);
          if (existing == null) {
            await _remote.createRoutine(model);
          } else {
            await _remote.updateRoutine(model);
          }
          await _local.markRoutineSynced(local.routineId);
        } catch (_) {}
      }
    }
  }

  Future<void> _saveLocal(RoutineModel model, {required bool pendingSync}) async {
    await _local.saveLocalRoutine(
      LocalRoutineRecord(
        routineId: model.id,
        userId: model.userId,
        name: model.name,
        description: model.description,
        createdAt: model.createdAt,
        updatedAt: model.updatedAt,
        exercisesJson:
            jsonEncode(model.exercises.map((e) => e.toJson()).toList()),
        pendingSync: pendingSync,
        isDeleted: false,
      ),
    );
  }

  Routine _localToEntity(LocalRoutineRecord local) {
    final exercises = (jsonDecode(local.exercisesJson) as List<dynamic>)
        .map((e) => RoutineExerciseModel.fromJson(e as Map<String, dynamic>))
        .toList();
    return RoutineModel(
      id: local.routineId,
      userId: local.userId,
      name: local.name,
      description: local.description,
      createdAt: local.createdAt,
      updatedAt: local.updatedAt,
      exercises: exercises,
    ).toEntity();
  }

  RoutineModel _mergeWithPendingLocal(
    RoutineModel remote,
    LocalRoutineRecord? local,
  ) {
    if (local == null || !local.pendingSync) return remote;

    final localExercises = (jsonDecode(local.exercisesJson) as List<dynamic>)
        .map((e) => RoutineExerciseModel.fromJson(e as Map<String, dynamic>))
        .toList();

    if (remote.exercises.isEmpty && localExercises.isNotEmpty) {
      return RoutineModel(
        id: remote.id,
        userId: remote.userId,
        name: remote.name,
        description: remote.description,
        createdAt: remote.createdAt,
        updatedAt: local.updatedAt.isAfter(remote.updatedAt)
            ? local.updatedAt
            : remote.updatedAt,
        exercises: localExercises,
      );
    }

    return remote;
  }
}
