import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_strings.dart';
import '../../../domain/entities/routine.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/routine_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/section_header.dart';
import 'widgets/routine_card.dart';

/// Routines list screen.
class RoutinesScreen extends ConsumerWidget {
  const RoutinesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GymAppBar(
        title: AppStrings.routines,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              onPressed: () => context.push('/routines/new'),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Nová'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
            ),
          ),
        ],
      ),
      body: routines.when(
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              message: 'Zatím žádné rutiny.',
              actionLabel: AppStrings.newRoutine,
              onAction: () => context.push('/routines/new'),
            );
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(routinesProvider),
            child: ReorderableListView.builder(
              padding: const EdgeInsets.all(16),
              buildDefaultDragHandles: false,
              itemCount: list.length,
              onReorder: (oldIndex, newIndex) {
                // Visual reorder only — persist on edit
              },
              itemBuilder: (context, index) {
                final routine = list[index];
                return RoutineCard(
                  key: ValueKey(routine.id),
                  routine: routine,
                  onTap: () => context.push('/routines/${routine.id}'),
                  onDelete: () => _confirmDelete(context, ref, routine),
                  dragHandle: ReorderableDragStartListener(
                    index: index,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Icon(
                        Icons.drag_handle,
                        size: 24,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Routine routine,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.deleteRoutine),
        content: const Text(AppStrings.deleteRoutineConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final repo = await ref.read(routineRepositoryProvider.future);
      await repo.deleteRoutine(routine.id);
      ref.invalidate(routinesProvider);
    }
  }
}
