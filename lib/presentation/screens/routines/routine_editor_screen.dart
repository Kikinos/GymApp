import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_strings.dart';
import '../../../domain/entities/exercise.dart';
import '../../../domain/entities/routine.dart';
import '../../providers/dependency_providers.dart';
import '../../providers/routine_provider.dart';
import '../../widgets/section_header.dart';
import 'widgets/routine_exercise_plan_card.dart';

/// Routine editor screen for create/edit.
class RoutineEditorScreen extends ConsumerStatefulWidget {
  const RoutineEditorScreen({this.routineId, super.key});

  final String? routineId;

  @override
  ConsumerState<RoutineEditorScreen> createState() =>
      _RoutineEditorScreenState();
}

class _RoutineEditorScreenState extends ConsumerState<RoutineEditorScreen> {
  final _nameController = TextEditingController();
  final _uuid = const Uuid();
  List<RoutineExercise> _exercises = [];
  bool _isLoading = true;
  bool _isSaving = false;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _loadRoutine();
  }

  Future<void> _loadRoutine() async {
    final user = ref.read(currentUserProvider);
    _userId = user?.id;

    if (widget.routineId != null) {
      final routine =
          await ref.read(routineByIdProvider(widget.routineId!).future);
      if (routine != null && mounted) {
        _nameController.text = routine.name;
        _exercises = List.from(routine.exercises);
      }
    }
    if (mounted) setState(() => _isLoading = false);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _addExercise() async {
    final exercise = await context.push<Exercise>('/pick-exercise');
    if (exercise == null || !mounted) return;

    setState(() {
      _exercises.add(
        RoutineExercise(
          id: _uuid.v4(),
          exerciseId: exercise.id,
          exerciseName: exercise.name,
          exerciseGifUrl: exercise.gifUrl,
          orderIndex: _exercises.length,
          sets: [RoutineSetPlan(id: _uuid.v4())],
        ),
      );
    });
  }

  Future<void> _save() async {
    if (_nameController.text.trim().isEmpty || _userId == null) return;

    setState(() => _isSaving = true);
    final repo = await ref.read(routineRepositoryProvider.future);
    final now = DateTime.now();

    final exercises = _exercises
        .asMap()
        .entries
        .map((e) => e.value.copyWith(orderIndex: e.key))
        .toList();

    if (widget.routineId != null) {
      final existing = await repo.getRoutineById(widget.routineId!);
      if (existing != null) {
        await repo.updateRoutine(
          existing.copyWith(
            name: _nameController.text.trim(),
            exercises: exercises,
            updatedAt: now,
          ),
        );
      }
    } else {
      await repo.createRoutine(
        Routine(
          id: _uuid.v4(),
          userId: _userId!,
          name: _nameController.text.trim(),
          createdAt: now,
          updatedAt: now,
          exercises: exercises,
        ),
      );
    }

    ref.invalidate(routinesProvider);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Text(
          widget.routineId == null
              ? AppStrings.newRoutine
              : AppStrings.editRoutine,
        ),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text(AppStrings.save),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: TextField(
              controller: _nameController,
              style: Theme.of(context).textTheme.titleLarge,
              decoration: const InputDecoration(
                labelText: AppStrings.routineName,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 18,
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: SectionHeader(title: 'Obsah tréninku'),
          ),
          Expanded(
            child: _exercises.isEmpty
                ? const Center(child: Text('Přidejte cviky do rutiny.'))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    itemCount: _exercises.length,
                    itemBuilder: (context, index) {
                      final ex = _exercises[index];
                      return RoutineExercisePlanCard(
                        key: ValueKey(ex.id),
                        exercise: ex,
                        onChanged: (updated) {
                          setState(() => _exercises[index] = updated);
                        },
                        onRemove: () {
                          setState(() => _exercises.removeAt(index));
                        },
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: FilledButton.icon(
                onPressed: _addExercise,
                icon: const Icon(LucideIcons.plus, size: 22),
                label: const Text(
                  AppStrings.addExercise,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
