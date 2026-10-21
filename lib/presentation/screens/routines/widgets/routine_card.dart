import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/czech_plural.dart';
import '../../../../domain/entities/routine.dart';
import '../../../widgets/section_header.dart';

/// Karta rutiny: velké průsvitné pořadové číslo, název, metadata a štítky
/// s cviky. Zvýrazněná karta má navíc tlačítko pro spuštění tréninku.
class RoutineCard extends StatelessWidget {
  const RoutineCard({
    required this.routine,
    required this.onTap,
    required this.onDelete,
    this.index,
    this.onStart,
    super.key,
  });

  final Routine routine;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  /// Pořadí v seznamu (0 = první), kreslí se jako „01".
  final int? index;

  /// Když je zadané, karta ukáže tlačítko SPUSTIT TRÉNINK.
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final count = routine.exercises.length;
    final meta = '${czechPlural(count, 'cvik', 'cviky', 'cviků')} · '
        '${_relativeDate(routine.updatedAt)}';
    final chips = routine.exercises.take(3).map((e) => e.exerciseName);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Dismissible(
        key: ValueKey(routine.id),
        direction: DismissDirection.endToStart,
        confirmDismiss: (_) async {
          onDelete();
          return false;
        },
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            color: AppColors.dangerFor(isDark),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Icon(Icons.delete_outline, color: Colors.white),
        ),
        child: AppCard(
          onTap: onTap,
          padding: EdgeInsets.zero,
          child: Stack(
            children: [
              if (index != null)
                Positioned(
                  top: -14,
                  right: 14,
                  child: ExcludeSemantics(
                    child: Text(
                      (index! + 1).toString().padLeft(2, '0'),
                      style: theme.textTheme.displayLarge?.copyWith(
                        fontSize: 88,
                        height: 1,
                        letterSpacing: -3,
                        color:
                            (isDark ? AppColors.primary : AppColors.accentInk)
                                .withValues(alpha: isDark ? 0.08 : 0.1),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      routine.name,
                      style: theme.textTheme.titleLarge?.copyWith(fontSize: 21),
                    ),
                    const SizedBox(height: 6),
                    Text(meta, style: theme.textTheme.bodyMedium),
                    if (chips.isNotEmpty) ...[
                      const SizedBox(height: 13),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: [
                          for (final name in chips) _Chip(label: name),
                        ],
                      ),
                    ],
                    if (onStart != null) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 50,
                        child: FilledButton(
                          onPressed: onStart,
                          style: FilledButton.styleFrom(
                            padding: EdgeInsets.zero,
                          ),
                          child: const Text(AppStrings.startWorkoutCaps),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _relativeDate(DateTime date) {
    final local = date.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    if (diff <= 0) return 'upraveno dnes';
    if (diff == 1) return 'upraveno včera';
    if (diff < 7) return 'upraveno před $diff dny';
    if (diff < 14) return 'upraveno před týdnem';
    return 'upraveno ${local.day}. ${local.month}. ${local.year}';
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 150),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color:
              isDark ? AppColors.surfaceVariant : AppColors.lightSurfaceVariant,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
      ),
    );
  }
}
