import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gym_log/data/datasources/local/isar_local_datasource.dart';
import 'package:gym_log/data/datasources/supabase/supabase_routine_datasource.dart';
import 'package:gym_log/data/models/routine_model.dart';
import 'package:gym_log/data/repositories/routine_repository_impl.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:mocktail/mocktail.dart';

class MockRoutineRemote extends Mock implements SupabaseRoutineDataSource {}

const _user = 'user-1';

Routine _routine(String id, String name, {String userId = _user}) => Routine(
      id: id,
      userId: userId,
      name: name,
      createdAt: DateTime(2026, 10),
      updatedAt: DateTime(2026, 10),
      exercises: const [
        RoutineExercise(
          id: 'ex-1',
          exerciseId: 'bench',
          exerciseName: 'Bench Press',
          orderIndex: 0,
          sets: [RoutineSetPlan(id: 's1', reps: 10, weight: 60)],
        ),
      ],
    );

void main() {
  late MockRoutineRemote remote;
  // Bez otevřeného Isaru běží lokální úložiště v paměti.
  late IsarLocalDataSource local;
  late RoutineRepositoryImpl repo;

  setUpAll(() {
    registerFallbackValue(RoutineModel.fromEntity(_routine('x', 'x')));
  });

  setUp(() {
    remote = MockRoutineRemote();
    local = IsarLocalDataSource();
    repo = RoutineRepositoryImpl(remote: remote, local: local);
  });

  void goOffline() {
    when(() => remote.saveRoutine(any()))
        .thenThrow(const SocketException('offline'));
    when(() => remote.deleteRoutine(any()))
        .thenThrow(const SocketException('offline'));
    when(() => remote.getRoutines(any()))
        .thenThrow(const SocketException('offline'));
  }

  void goOnline({List<RoutineModel> serverRoutines = const []}) {
    // Neúspěšné offline pokusy se do ověřování nepočítají.
    clearInteractions(remote);
    when(() => remote.saveRoutine(any())).thenAnswer(
      (inv) async => inv.positionalArguments.first as RoutineModel,
    );
    when(() => remote.deleteRoutine(any())).thenAnswer((_) async {});
    when(() => remote.getRoutines(any()))
        .thenAnswer((_) async => serverRoutines);
  }

  test('rutina uložená offline se po připojení odešle', () async {
    goOffline();
    await repo.createRoutine(_routine('r1', 'Push'));
    expect(await local.getPendingSyncRoutines(), hasLength(1));

    goOnline();
    await repo.syncPendingChanges(_user);

    verify(() => remote.saveRoutine(any())).called(1);
    expect(await local.getPendingSyncRoutines(), isEmpty);
  });

  test('synchronizace neodešle rutiny jiného uživatele', () async {
    goOffline();
    await repo.createRoutine(_routine('r1', 'Cizí', userId: 'user-2'));

    goOnline();
    await repo.syncPendingChanges(_user);

    verifyNever(() => remote.saveRoutine(any()));
    expect(await local.getPendingSyncRoutines(), hasLength(1));
  });

  test('neodeslaná úprava se při načtení seznamu nepřepíše serverem', () async {
    final server = RoutineModel.fromEntity(_routine('r1', 'Push'));
    goOnline(serverRoutines: [server]);
    await repo.getRoutines(_user);

    goOffline();
    await repo.updateRoutine(_routine('r1', 'Push upraveno'));

    // Server dostupný jen pro čtení: odeslání selže, stažení projde.
    when(() => remote.getRoutines(any())).thenAnswer((_) async => [server]);
    final routines = await repo.getRoutines(_user);

    expect(routines.single.name, 'Push upraveno');
  });

  test('smazání offline se při načtení seznamu neobnoví', () async {
    final server = RoutineModel.fromEntity(_routine('r1', 'Push'));
    goOnline(serverRoutines: [server]);
    await repo.getRoutines(_user);

    goOffline();
    await repo.deleteRoutine('r1');

    when(() => remote.getRoutines(any())).thenAnswer((_) async => [server]);
    expect(await repo.getRoutines(_user), isEmpty);
  });

  test('načtení seznamu nejdřív odešle čekající změny', () async {
    goOffline();
    await repo.createRoutine(_routine('r1', 'Push'));

    goOnline();
    await repo.getRoutines(_user);

    verifyInOrder([
      () => remote.saveRoutine(any()),
      () => remote.getRoutines(_user),
    ]);
  });

  test('odhlášení smaže lokální rutiny, neodeslané ponechá', () async {
    goOnline();
    await repo.createRoutine(_routine('r1', 'Push'));
    goOffline();
    await repo.createRoutine(_routine('r2', 'Pull'));

    await repo.clearLocalData(_user);

    final left = await local.getLocalRoutines(_user);
    expect(left.map((r) => r.routineId), ['r2']);
    expect(left.single.pendingSync, isTrue);
  });

  test('smazání účtu nic neodesílá a smaže i neodeslané změny', () async {
    goOffline();
    await repo.createRoutine(_routine('r1', 'Push'));
    goOnline();

    await repo.clearLocalData(_user, keepPending: false);

    // Účet na serveru už neexistuje, odeslání by jen selhalo.
    verifyNever(() => remote.saveRoutine(any()));
    expect(await local.getLocalRoutines(_user), isEmpty);
  });
}
