import 'package:flutter/material.dart';

import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/utils/czech_plural.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';

/// Karta rutiny: název, metadata a štítky s prvními cviky. Trénink se
/// spouští z detailu rutiny nebo ze středového tlačítka lišty.
class RoutineCard extends StatelessWidget {
  const RoutineCard({
    required this.routine,
    required this.onTap,
    required this.onDelete,
    super.key,
  });

  final Routine routine;
  final VoidCallback onTap;
  final VoidCallback onDelete;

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
