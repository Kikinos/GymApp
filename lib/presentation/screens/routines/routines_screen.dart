import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';
import '../../../domain/entities/routine.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/routine_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/error_view.dart';
import '../../widgets/section_header.dart';
import '../../widgets/start_workout.dart';
import 'widgets/routine_card.dart';

/// Seznam rutin.
class RoutinesScreen extends ConsumerWidget {
  const RoutinesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final routines = ref.watch(routinesProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.readableAccent(isDark);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GymAppBar(
        title: AppStrings.routines,
        actions: [
          Tooltip(
            message: AppStrings.newRoutine,
            child: OutlinedButton(
              onPressed: () => context.push('/routines/new'),
              style: OutlinedButton.styleFrom(
                foregroundColor: accent,
                side: BorderSide(color: accent),
                fixedSize: const Size(46, 46),
                minimumSize: const Size(46, 46),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              child: const Icon(
                LucideIcons.plus,
                size: 22,
                semanticLabel: AppStrings.newRoutine,
              ),
            ),
          ),
        ],
      ),
      body: routines.when(
        data: (list) {
          if (list.isEmpty) {
            return EmptyState(
              message: AppStrings.noRoutinesYet,
              actionLabel: AppStrings.newRoutine,
              onAction: () => context.push('/routines/new'),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(routinesProvider);
              await ref.read(routinesProvider.future);
            },
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
              itemCount: list.length,
              itemBuilder: (context, index) {
                final routine = list[index];
                return RoutineCard(
                  key: ValueKey(routine.id),
                  routine: routine,
                  index: index,
                  // Jako v návrhu: první rutina je rozbalená s tlačítkem
                  // startu, ostatní se spouštějí z detailu nebo z lišty.
                  onStart: index == 0
                      ? () => startRoutineWorkout(context, ref, routine)
                      : null,
                  onTap: () => context.push('/routines/${routine.id}'),
                  onDelete: () => _confirmDelete(context, ref, routine),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, st) => ErrorView(
          error: e,
          stackTrace: st,
          onRetry: () => ref.invalidate(routinesProvider),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Routine routine,
  ) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.deleteRoutine),
        content: Text('Rutina „${routine.name}" se smaže natrvalo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerFor(isDark),
              foregroundColor: Colors.white,
            ),
            child: const Text(AppStrings.delete),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    try {
      final repo = await ref.read(routineRepositoryProvider.future);
      await repo.deleteRoutine(routine.id);
      ref.invalidate(routinesProvider);
    } catch (e, st) {
      developer.log('deleteRoutine failed', error: e, stackTrace: st);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(ErrorView.messageFor(e))),
        );
      }
    }
  }
}
