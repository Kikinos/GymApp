import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/domain/entities/exercise.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/providers/routine_provider.dart';
import 'package:gym_log/presentation/screens/routines/widgets/routine_exercise_plan_card.dart';
import 'package:gym_log/presentation/widgets/error_view.dart';
import 'package:gym_log/presentation/widgets/section_header.dart';
import 'package:uuid/uuid.dart';

/// Vytvoření a úprava rutiny.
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

  /// Změny, které by se odchodem ztratily.
  bool _dirty = false;
  String? _nameError;
  Object? _loadError;
  String? _userId;

  @override
  void initState() {
    super.initState();
    _loadRoutine();
  }

  Future<void> _loadRoutine() async {
    _userId = ref.read(currentUserProvider)?.id;
    try {
      if (widget.routineId != null) {
        final routine =
            await ref.read(routineByIdProvider(widget.routineId!).future);
        if (routine != null && mounted) {
          _nameController.text = routine.name;
          _exercises = List.from(routine.exercises);
        }
      }
    } catch (e, st) {
      developer.log('loadRoutine failed', error: e, stackTrace: st);
      _loadError = e;
    } finally {
      // Dřív chyba načtení nechala _isLoading navždy true — věčný spinner.
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<void> _addExercise() async {
    final exercise = await context.push<Exercise>('/pick-exercise');
    if (exercise == null || !mounted) return;

    setState(() {
      _dirty = true;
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
    final name = _nameController.text.trim();
    // Dřív tlačítko při prázdném názvu tiše nedělalo nic.
    if (name.isEmpty) {
      setState(() => _nameError = AppStrings.errorRoutineNameRequired);
      return;
    }
    if (_userId == null) {
      _showMessage(AppStrings.errorGeneric);
      return;
    }

    setState(() {
      _isSaving = true;
      _nameError = null;
    });
    try {
      final repo = await ref.read(routineRepositoryProvider.future);
      final now = DateTime.now();
      final exercises = [
        for (final (i, e) in _exercises.indexed) e.copyWith(orderIndex: i),
      ];

      if (widget.routineId != null) {
        final existing = await repo.getRoutineById(widget.routineId!);
        // Rutina mezitím zmizela (smazaná jinde, offline bez kopie) —
        // úpravy se nesmí tiše zahodit, uživatel zůstane v editoru.
        if (existing == null) {
          _showMessage(AppStrings.routineNotFound);
          return;
        }
        await repo.updateRoutine(
          existing.copyWith(name: name, exercises: exercises, updatedAt: now),
        );
      } else {
        await repo.createRoutine(
          Routine(
            id: _uuid.v4(),
            userId: _userId!,
            name: name,
            createdAt: now,
            updatedAt: now,
            exercises: exercises,
          ),
        );
      }

      ref.invalidate(routinesProvider);
      if (widget.routineId != null) {
        ref.invalidate(routineByIdProvider(widget.routineId!));
      }
      _dirty = false;
      if (mounted) context.pop();
    } catch (e, st) {
      developer.log('saveRoutine failed', error: e, stackTrace: st);
      _showMessage(ErrorView.messageFor(e));
    } finally {
      // Dřív chyba nechala spinner v liště točit napořád.
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<bool> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(AppStrings.unsavedTitle),
        content: const Text(AppStrings.unsavedBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(AppStrings.discard),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(AppStrings.keepEditing),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.readableAccent(isDark);

    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(),
        body: ErrorView(
          error: _loadError,
          onRetry: () {
            setState(() {
              _isLoading = true;
              _loadError = null;
            });
            _loadRoutine();
          },
        ),
      );
    }

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard();
        if (discard && context.mounted) {
          setState(() => _dirty = false);
          context.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: TextField(
            controller: _nameController,
            onChanged: (_) {
              _markDirty();
              if (_nameError != null) setState(() => _nameError = null);
            },
            textCapitalization: TextCapitalization.sentences,
            // Stejný limit hlídá i databáze (routines_name_length).
            inputFormatters: [LengthLimitingTextInputFormatter(100)],
            style: theme.textTheme.titleLarge?.copyWith(fontSize: 24),
            decoration: InputDecoration(
              hintText: AppStrings.routineName,
              errorText: _nameError,
              filled: false,
              isDense: true,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          actions: [
            TextButton(
              onPressed: _isSaving ? null : _save,
              style: TextButton.styleFrom(
                foregroundColor: accent,
                textStyle: theme.textTheme.titleSmall?.copyWith(fontSize: 15),
              ),
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(AppStrings.save),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: SectionHeader(title: AppStrings.routineContent),
                  ),
                  Expanded(
                    child: _exercises.isEmpty
                        ? Center(
                            child: Text(
                              AppStrings.addExercisesHint,
                              style: theme.textTheme.bodyMedium,
                            ),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                            itemCount: _exercises.length,
                            itemBuilder: (context, index) {
                              final ex = _exercises[index];
                              return RoutineExercisePlanCard(
                                key: ValueKey(ex.id),
                                exercise: ex,
                                index: index,
                                onChanged: (updated) => setState(() {
                                  _dirty = true;
                                  _exercises[index] = updated;
                                }),
                                onRemove: () => setState(() {
                                  _dirty = true;
                                  _exercises.removeAt(index);
                                }),
                              );
                            },
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                    child: SizedBox(
                      height: 56,
                      child: OutlinedButton(
                        onPressed: _addExercise,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: accent,
                          side: BorderSide(color: accent),
                          textStyle: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.3,
                          ),
                        ),
                        child: const Text(AppStrings.addExerciseCaps),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
