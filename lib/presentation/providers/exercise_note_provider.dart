import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';

/// Poznámky přihlášeného uživatele ke cvikům: ID cviku → text.
final exerciseNotesProvider = FutureProvider<Map<String, String>>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const {};
  return ref.watch(exerciseNoteRepositoryProvider).getNotes();
});
