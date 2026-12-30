import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/presentation/providers/exercise_provider.dart';
import 'package:gym_log/presentation/widgets/exercise_labels.dart';

/// Muscle-group filter chips for exercise lists.
class ExerciseFilterPanel extends ConsumerWidget {
  const ExerciseFilterPanel({required this.scope, super.key});

  /// Který stav vyhledávání panel filtruje (katalog, nebo výběr cviku).
  final ExerciseSearchScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final search = exerciseSearchProvider(scope);
    final state = ref.watch(search);
    final muscles = ref.watch(muscleListProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.total > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Text(
              'Zobrazeno ${state.exercises.length} z ${state.total} · A→Z',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Svalová skupina',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppColors.readableAccent(
                        Theme.of(context).brightness == Brightness.dark,
                      ),
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                'Filtruje podle hlavního svalu, na který cvik cílí',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        muscles.when(
          data: (all) => _FilterRow(
            children: [
              _FilterChip(
                label: 'Vše',
                selected: state.selectedTargetMuscle == null,
                onTap: () => ref.read(search.notifier).selectTargetMuscle(null),
              ),
              ...popularMuscles.map(
                (m) => _FilterChip(
                  label: muscleLabel(m),
                  selected: state.selectedTargetMuscle == m,
                  onTap: () => ref.read(search.notifier).selectTargetMuscle(m),
                ),
              ),
              _FilterChip(
                label: 'Další…',
                selected: false,
                onTap: () => _openMusclePicker(context, ref, all),
              ),
            ],
          ),
          loading: () => const SizedBox(height: 48),
          error: (_, __) => const SizedBox.shrink(),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  Future<void> _openMusclePicker(
    BuildContext context,
    WidgetRef ref,
    List<String> allMuscles,
  ) async {
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _MusclePickerSheet(muscles: allMuscles),
    );
    if (selected == null) return;
    ref
        .read(exerciseSearchProvider(scope).notifier)
        .selectTargetMuscle(selected);
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: children
            .map(
              (c) =>
                  Padding(padding: const EdgeInsets.only(right: 8), child: c),
            )
            .toList(),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      selectedColor: AppColors.primary.withValues(alpha: 0.2),
      side: BorderSide(
        color: selected
            ? AppColors.primary
            : AppColors.primary.withValues(alpha: 0.25),
      ),
      onSelected: (_) => onTap(),
    );
  }
}

class _MusclePickerSheet extends StatefulWidget {
  const _MusclePickerSheet({required this.muscles});

  final List<String> muscles;

  @override
  State<_MusclePickerSheet> createState() => _MusclePickerSheetState();
}

class _MusclePickerSheetState extends State<_MusclePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final filtered = widget.muscles.where((m) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return m.toLowerCase().contains(q) ||
          muscleLabel(m).toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) => muscleLabel(a).compareTo(muscleLabel(b)));

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.surface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Text(
            'Vyber svalovou skupinu',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Hledat…',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final muscle = filtered[index];
                return ListTile(
                  title: Text(muscleLabel(muscle)),
                  onTap: () => Navigator.pop(context, muscle),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
