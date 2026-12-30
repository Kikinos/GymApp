import 'dart:convert';
import 'dart:developer' as developer;

import 'package:gym_log/data/datasources/local/isar_local_datasource.dart';
import 'package:gym_log/data/datasources/local/local_records.dart';
import 'package:gym_log/data/datasources/supabase/supabase_routine_datasource.dart';
import 'package:gym_log/data/models/routine_model.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/domain/repositories/routine_repository.dart';
import 'package:uuid/uuid.dart';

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

  /// Běžící synchronizace — souběžná volání (návrat sítě + načtení seznamu)
  /// na ni počkají, místo aby posílala stejné změny dvakrát.
  Future<void>? _syncing;

  @override
  Future<List<Routine>> getRoutines(String userId) async {
    // Neodeslané změny se nejdřív zkusí poslat. Jinak by je stažený
    // serverový stav přepsal (úprava) nebo vrátil zpět (smazání).
    await syncPendingChanges(userId);

    try {
      final epoch = _clearEpoch;
      final remote = await _remote.getRoutines(userId);
      final pending = {
        for (final l in await _local.getPendingSyncRoutines())
          if (l.userId == userId) l.routineId: l,
      };

      final result = <Routine>[];
      for (final r in remote) {
        final local = pending[r.id];
        if (local == null) {
          // Mezitím proběhlo odhlášení — data se nesmí vrátit na zařízení.
          if (epoch == _clearEpoch) await _saveLocal(r, pendingSync: false);
          result.add(r.toEntity());
        } else if (!local.isDeleted) {
          // Lokální změna, kterou se zatím nepodařilo odeslat, je novější.
          result.add(_localToEntity(local));
        }
      }

      for (final local in pending.values) {
        if (local.isDeleted) continue;
        if (result.any((r) => r.id == local.routineId)) continue;
        result.add(_localToEntity(local));
      }

      return result;
    } catch (e, st) {
      developer.log(
        'getRoutines remote failed, using local',
        error: e,
        stackTrace: st,
      );
      final local = await _local.getLocalRoutines(userId);
      return local.map(_localToEntity).toList();
    }
  }

  @override
  Future<Routine?> getRoutineById(String id) async {
    final local = await _local.getLocalRoutine(id);
    if (local != null && local.pendingSync) {
      return local.isDeleted ? null : _localToEntity(local);
    }

    try {
      final epoch = _clearEpoch;
      final remote = await _remote.getRoutineById(id);
      if (remote != null) {
        if (epoch == _clearEpoch) await _saveLocal(remote, pendingSync: false);
        return remote.toEntity();
      }
    } catch (e, st) {
      developer.log(
        'getRoutineById remote failed, using local',
        error: e,
        stackTrace: st,
      );
      if (local != null && !local.isDeleted) return _localToEntity(local);
    }
    return null;
  }

  @override
  Future<Routine> createRoutine(Routine routine) async {
    final id = routine.id.isEmpty ? _uuid.v4() : routine.id;
    final now = DateTime.now();
    final entity = routine.copyWith(
      id: id,
      createdAt: now,
      updatedAt: now,
      exercises: _withIdsAndOrder(routine.exercises),
    );
    return _save(entity);
  }

  @override
  Future<Routine> updateRoutine(Routine routine) {
    return _save(
      routine.copyWith(
        updatedAt: DateTime.now(),
        exercises: _withIdsAndOrder(routine.exercises),
      ),
    );
  }

  /// Uloží rutinu nejdřív lokálně (čeká na odeslání), pak na server.
  /// Bez sítě zůstane lokální kopie a odešle ji [syncPendingChanges].
  Future<Routine> _save(Routine entity) async {
    final model = RoutineModel.fromEntity(entity);
    await _saveLocal(model, pendingSync: true);

    final epoch = _clearEpoch;
    try {
      final saved = await _remote.saveRoutine(model);
      if (epoch == _clearEpoch) await _saveLocal(saved, pendingSync: false);
      return saved.toEntity();
    } catch (e, st) {
      developer.log(
        'saveRoutine remote failed, kept local copy',
        error: e,
        stackTrace: st,
      );
      return entity;
    }
  }

  /// Doplní chybějící ID a srovná pořadí cviků podle pozice v seznamu.
  List<RoutineExercise> _withIdsAndOrder(List<RoutineExercise> exercises) {
    return exercises
        .asMap()
        .entries
        .map(
          (e) => e.value.copyWith(
            id: e.value.id.isEmpty ? _uuid.v4() : e.value.id,
            orderIndex: e.key,
          ),
        )
        .toList();
  }

  @override
  Future<void> deleteRoutine(String id) async {
    final local = await _local.getLocalRoutine(id);
    if (local != null) {
      local
        ..isDeleted = true
        ..pendingSync = true;
      await _local.saveLocalRoutine(local);
    }
    try {
      await _remote.deleteRoutine(id);
      if (local != null) {
        await _local.markRoutineSynced(id);
      }
    } catch (e, st) {
      developer.log(
        'deleteRoutine remote failed, will retry on sync',
        error: e,
        stackTrace: st,
      );
    }
  }

  @override
  Future<void> syncPendingChanges(String userId) {
    return _syncing ??=
        _syncPending(userId).whenComplete(() => _syncing = null);
  }

  /// Zvýší se při každém vymazání lokálních dat. Synchronizace, která
  /// začala před ním, pak už nic lokálně nezapíše.
  int _clearEpoch = 0;

  @override
  Future<void> clearLocalData(String userId, {bool keepPending = true}) async {
    if (keepPending) {
      try {
        // Bez sítě se dlouho nečeká — odhlášení nesmí viset.
        await syncPendingChanges(userId).timeout(const Duration(seconds: 5));
      } catch (e, st) {
        developer.log(
          'sync before sign-out failed, unsynced routines kept',
          error: e,
          stackTrace: st,
        );
      }
    }
    _clearEpoch++;
    // Při odhlášení neodeslané změny zůstanou (jsou vázané na userId)
    // a odešlou se po dalším přihlášení stejného uživatele; smazat je by
    // znamenalo ztrátu dat. Po smazání účtu už není kam je odeslat.
    await _local.clearUserData(keepPendingSync: keepPending);
  }

  Future<void> _syncPending(String userId) async {
    final epoch = _clearEpoch;
    final pending = await _local.getPendingSyncRoutines();
    // Rutiny jiného uživatele (z dřívějšího přihlášení) se nesmí odeslat
    // pod aktuálním účtem.
    for (final local in pending.where((l) => l.userId == userId)) {
      try {
        if (local.isDeleted) {
          await _remote.deleteRoutine(local.routineId);
        } else {
          final saved = await _remote.saveRoutine(_localToModel(local));
          // Mezitím proběhlo odhlášení — data se nesmí vrátit na zařízení.
          if (epoch != _clearEpoch) return;
          await _saveLocal(saved, pendingSync: false);
        }
        if (epoch != _clearEpoch) return;
        await _local.markRoutineSynced(local.routineId);
      } catch (e, st) {
        developer.log(
          'sync of routine ${local.routineId} failed, will retry',
          error: e,
          stackTrace: st,
        );
      }
    }
  }

  Future<void> _saveLocal(
    RoutineModel model, {
    required bool pendingSync,
  }) async {
    await _local.saveLocalRoutine(
      LocalRoutineRecord(
        routineId: model.id,
        userId: model.userId,
        name: model.name,
        createdAt: model.createdAt,
        updatedAt: model.updatedAt,
        exercisesJson:
            jsonEncode(model.exercises.map((e) => e.toJson()).toList()),
        pendingSync: pendingSync,
      ),
    );
  }

  RoutineModel _localToModel(LocalRoutineRecord local) {
    final exercises = (jsonDecode(local.exercisesJson) as List<dynamic>)
        .map((e) => RoutineExerciseModel.fromJson(e as Map<String, dynamic>))
        .toList();
    return RoutineModel(
      id: local.routineId,
      userId: local.userId,
      name: local.name,
      createdAt: local.createdAt,
      updatedAt: local.updatedAt,
      exercises: exercises,
    );
  }

  Routine _localToEntity(LocalRoutineRecord local) =>
      _localToModel(local).toEntity();
}
