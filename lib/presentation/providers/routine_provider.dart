import 'dart:developer' as developer;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';

/// All routines for current user.
final routinesProvider = FutureProvider<List<Routine>>((ref) async {
  final user = ref.watch(currentUserProvider);
  // Po odhlášení se seznam sám vyprázdní.
  if (user == null) return [];
  final repo = await ref.watch(routineRepositoryProvider.future);
  return repo.getRoutines(user.id);
});

/// Rutiny, které uživatel právě smazal a ještě může smazání vrátit.
/// Seznam je skryje, na serveru se smažou až po vypršení nabídky „Zpět“.
final hiddenRoutineIdsProvider = StateProvider<Set<String>>((ref) => const {});

/// Single routine by ID.
final routineByIdProvider =
    FutureProvider.family<Routine?, String>((ref, id) async {
  final repo = await ref.watch(routineRepositoryProvider.future);
  return repo.getRoutineById(id);
});

/// Po návratu připojení odešle rutiny upravené offline.
///
/// Sledovat ho stačí v kořeni aplikace. Při spuštění se změny odešlou
/// samy — [routinesProvider] před stažením seznamu synchronizuje.
final routineSyncProvider = Provider<void>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return;

  var wasOffline = false;
  final subscription = Connectivity().onConnectivityChanged.listen(
    (results) async {
      final online = results.any((r) => r != ConnectivityResult.none);
      final reconnected = online && wasOffline;
      wasOffline = !online;
      if (!reconnected) return;

      try {
        final repo = await ref.read(routineRepositoryProvider.future);
        await repo.syncPendingChanges(user.id);
        ref.invalidate(routinesProvider);
      } catch (e, st) {
        developer.log(
          'routine sync after reconnect failed',
          error: e,
          stackTrace: st,
        );
      }
    },
    // Na některých linuxových systémech chybí NetworkManager — synchronizace
    // pak proběhne jen při dalším načtení seznamu rutin.
    onError: (Object e, StackTrace st) =>
        developer.log('connectivity stream failed', error: e, stackTrace: st),
  );
  ref.onDispose(subscription.cancel);
});
