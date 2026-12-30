import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/providers/routine_provider.dart';
import 'package:gym_log/presentation/screens/routines/widgets/routine_card.dart';
import 'package:gym_log/presentation/widgets/empty_state.dart';
import 'package:gym_log/presentation/widgets/error_view.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';
import 'package:lucide_icons/lucide_icons.dart';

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
          // Katalog cviků jde procházet i mimo výběr cviku do rutiny.
          IconButton(
            onPressed: () => context.push('/exercises'),
            tooltip: AppStrings.exercises,
            icon: const Icon(LucideIcons.bookOpen, size: 22),
          ),
          const SizedBox(width: 4),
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
          final hiddenIds = ref.watch(hiddenRoutineIdsProvider);
          final visible = list.where((r) => !hiddenIds.contains(r.id)).toList();
          if (visible.isEmpty) {
            return EmptyState(
              message: AppStrings.noRoutinesYet,
              hint: AppStrings.noRoutinesHint,
              icon: LucideIcons.list,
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
              itemCount: visible.length,
              itemBuilder: (context, index) {
                final routine = visible[index];
                return RoutineCard(
                  key: ValueKey(routine.id),
                  routine: routine,
                  onTap: () => context.push('/routines/${routine.id}'),
                  onDelete: () => _deleteWithUndo(context, ref, routine),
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

  /// Smaže rutinu s možností to do pár sekund vrátit.
  ///
  /// Rutina z obrazovky zmizí hned, ale na serveru se smaže až po zavření
  /// snackbaru. „Zpět“ ji tak vrátí beze změny, včetně vazby tréninků
  /// v historii (`workout_sessions.routine_id`), kterou by smazání zrušilo.
  void _deleteWithUndo(BuildContext context, WidgetRef ref, Routine routine) {
    // Kontejner přežije i odchod z obrazovky, WidgetRef ne.
    final container = ProviderScope.containerOf(context, listen: false);
    final hidden = container.read(hiddenRoutineIdsProvider.notifier);
    hidden.state = {...hidden.state, routine.id};

    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    messenger
        .showSnackBar(
          SnackBar(
            content: Text('Rutina „${routine.name}“ smazána.'),
            duration: const Duration(seconds: 5),
            // Snackbar s akcí by jinak zůstal viset, dokud ho uživatel
            // nezavře, a rutina by se nikdy nesmazala.
            persist: false,
            action: SnackBarAction(label: AppStrings.undo, onPressed: () {}),
          ),
        )
        .closed
        .then((reason) async {
      if (reason == SnackBarClosedReason.action) {
        hidden.state = {...hidden.state}..remove(routine.id);
        return;
      }
      try {
        final repo = await container.read(routineRepositoryProvider.future);
        await repo.deleteRoutine(routine.id);
      } catch (e, st) {
        developer.log('deleteRoutine failed', error: e, stackTrace: st);
        messenger.showSnackBar(
          SnackBar(content: Text(ErrorView.messageFor(e))),
        );
      }
      container.invalidate(routinesProvider);
      hidden.state = {...hidden.state}..remove(routine.id);
    });
  }
}
