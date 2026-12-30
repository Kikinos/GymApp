import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/constants/app_strings.dart';
import 'package:gym_log/core/theme/app_decorations.dart';
import 'package:gym_log/core/utils/czech_plural.dart';
import 'package:gym_log/core/utils/duration_formatter.dart';
import 'package:gym_log/domain/entities/routine.dart';
import 'package:gym_log/presentation/providers/active_workout_provider.dart';
import 'package:gym_log/presentation/providers/routine_provider.dart';
import 'package:gym_log/presentation/widgets/app_background.dart';
import 'package:gym_log/presentation/widgets/start_workout.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Main shell with bottom navigation and inline center workout action.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({required this.child, super.key});

  final Widget child;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  Widget get child => widget.child;

  @override
  void initState() {
    super.initState();
    // Po zabití aplikace nebo obnovení stránky zůstal trénink jen jako
    // koncept — nabídne se hned po přihlášení.
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerRestore());
  }

  Future<void> _offerRestore() async {
    try {
      final restored = await offerDraftRestore(context, ref);
      if (!mounted || !(restored ?? false)) return;
      final state = ref.read(activeWorkoutProvider);
      if (state != null) unawaited(context.push('/workout/${state.sessionId}'));
    } catch (e, st) {
      developer.log('draft restore offer failed', error: e, stackTrace: st);
    }
  }

  static const _routes = ['/home', '/routines', '/history', '/profile'];

  int _currentIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/home')) return 0;
    if (location.startsWith('/routines')) return 1;
    if (location.startsWith('/history')) return 2;
    if (location.startsWith('/profile')) return 3;
    // Katalog se otevírá z obrazovky Rutiny.
    if (location.startsWith('/exercises')) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final index = _currentIndex(context);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AppBackground(),
          child,
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _RunningWorkoutBar(),
          _GymBottomBar(
            currentIndex: index,
            onDestinationSelected: (i) => context.go(_routes[i]),
            onStartWorkout: () => _showStartWorkoutSheet(context, ref),
          ),
        ],
      ),
    );
  }

  Future<void> _showStartWorkoutSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    // Rutiny čekající na smazání (snackbar „Zpět“) se nenabízí.
    final hiddenIds = ref.read(hiddenRoutineIdsProvider);
    final routines = (await ref.read(routinesProvider.future))
        .where((r) => !hiddenIds.contains(r.id))
        .toList();
    if (!context.mounted) return;

    if (routines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.createRoutineFirst)),
      );
      unawaited(context.push('/routines/new'));
      return;
    }

    final selected = await showModalBottomSheet<Routine>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _RoutinePickerSheet(routines: routines),
    );

    if (selected == null || !context.mounted) return;
    await startRoutineWorkout(context, ref, selected);
  }
}

/// Lišta běžícího tréninku nad spodní navigací.
///
/// Bez ní se k tréninku po odchodu z jeho obrazovky nedalo vrátit.
/// Otevře se klepnutím nebo přejetím nahoru.
class _RunningWorkoutBar extends ConsumerWidget {
  const _RunningWorkoutBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(
      activeWorkoutProvider.select(
        (s) => s == null ? null : (id: s.sessionId, elapsed: s.elapsedSeconds),
      ),
    );
    if (running == null) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final accent = AppColors.readableAccent(isDark);
    final time = formatDurationHms(running.elapsed);
    void open() => context.push('/workout/${running.id}');

    return Semantics(
      button: true,
      label: '${AppStrings.workoutInProgress}, $time',
      hint: AppStrings.openWorkout,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open,
        onVerticalDragEnd: (details) {
          // Přejetí nahoru.
          if ((details.primaryVelocity ?? 0) < -150) open();
        },
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 9),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.surfaceVariant
                : AppColors.lightSurfaceVariant,
            border: Border(
              top: BorderSide(
                color: isDark ? AppColors.outline : AppColors.lightOutline,
              ),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Úchyt naznačuje, že jde lištu vytáhnout nahoru.
              Container(
                width: 32,
                height: 3,
                decoration: BoxDecoration(
                  color: isDark ? AppColors.outline : AppColors.lightOutline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    time,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontSize: 20,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GymBottomBar extends StatelessWidget {
  const _GymBottomBar({
    required this.currentIndex,
    required this.onDestinationSelected,
    required this.onStartWorkout,
  });

  final int currentIndex;
  final ValueChanged<int> onDestinationSelected;
  final VoidCallback onStartWorkout;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? AppColors.background : AppColors.lightSurface,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.outline : AppColors.lightOutline,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              _NavSlot(
                icon: LucideIcons.home,
                label: AppStrings.home,
                selected: currentIndex == 0,
                onTap: () => onDestinationSelected(0),
              ),
              _NavSlot(
                icon: LucideIcons.list,
                label: AppStrings.routines,
                selected: currentIndex == 1,
                onTap: () => onDestinationSelected(1),
              ),
              _CenterWorkoutSlot(onTap: onStartWorkout),
              _NavSlot(
                icon: LucideIcons.history,
                label: AppStrings.history,
                selected: currentIndex == 2,
                onTap: () => onDestinationSelected(2),
              ),
              _NavSlot(
                icon: LucideIcons.user,
                label: AppStrings.profile,
                selected: currentIndex == 3,
                onTap: () => onDestinationSelected(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavSlot extends StatelessWidget {
  const _NavSlot({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = selected
        ? AppColors.readableAccent(isDark)
        : (isDark ? AppColors.onSurface : AppColors.lightOnSurface);

    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 21, color: color),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Zvednuté limetkové tlačítko startu tréninku uprostřed lišty.
class _CenterWorkoutSlot extends StatelessWidget {
  const _CenterWorkoutSlot({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Záře se kreslí přes DecoratedBox, ne přes Ink — Ink ořezává svou
    // dekoraci do obdélníku tlačítka a ze záře pak zbyl zelený čtverec.
    return Expanded(
      child: Center(
        child: Tooltip(
          message: AppStrings.startWorkout,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.primary,
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? AppColors.primary.withValues(alpha: 0.35)
                      : const Color(0x24101410),
                  blurRadius: isDark ? 18 : 10,
                  offset: Offset(0, isDark ? 0 : 3),
                ),
              ],
            ),
            child: Material(
              type: MaterialType.transparency,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: const SizedBox.square(
                  dimension: 52,
                  child: Icon(
                    LucideIcons.play,
                    color: AppColors.onPrimary,
                    size: 22,
                    semanticLabel: AppStrings.startWorkout,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoutinePickerSheet extends StatelessWidget {
  const _RoutinePickerSheet({required this.routines});

  final List<Routine> routines;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      // S mnoha rutinami se seznam posouvá, místo aby přetekl.
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.8,
      ),
      decoration: AppDecorations.glowCard(isDark),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: AppDecorations.limeCircle(isDark: isDark),
                    child: const Icon(
                      LucideIcons.dumbbell,
                      color: AppColors.onPrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    AppStrings.startWorkout,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ),
            Divider(
              height: 1,
              color: (isDark ? AppColors.outline : AppColors.lightOutline)
                  .withValues(alpha: 0.6),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ...routines.indexed.map(
                    (entry) => ListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 20),
                      leading: Text(
                        (entry.$1 + 1).toString().padLeft(2, '0'),
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: AppColors.readableAccent(isDark),
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      minLeadingWidth: 24,
                      title: Text(entry.$2.name),
                      subtitle: Text(
                        czechPlural(
                          entry.$2.exercises.length,
                          'cvik',
                          'cviky',
                          'cviků',
                        ),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 18),
                      onTap: () => Navigator.pop(context, entry.$2),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
