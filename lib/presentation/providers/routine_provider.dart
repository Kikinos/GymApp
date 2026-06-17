import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/routine.dart';
import 'dependency_providers.dart';

/// All routines for current user.
final routinesProvider = FutureProvider<List<Routine>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return [];
  final repo = await ref.watch(routineRepositoryProvider.future);
  return repo.getRoutines(user.id);
});

/// Single routine by ID.
final routineByIdProvider = FutureProvider.family<Routine?, String>((ref, id) async {
  final repo = await ref.watch(routineRepositoryProvider.future);
  return repo.getRoutineById(id);
});
