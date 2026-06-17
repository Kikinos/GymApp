import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/theme/app_decorations.dart';
import '../../domain/entities/routine.dart';
import '../providers/active_workout_provider.dart';
import '../providers/dependency_providers.dart';
import '../providers/routine_provider.dart';
import 'app_background.dart';

/// Main shell with bottom navigation and inline center workout action.
class MainShell extends ConsumerWidget {
  const MainShell({required this.child, super.key});

  final Widget child;

  static const _routes = ['/home', '/routines', '/history', '/profile'];

  int _currentIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/home')) return 0;
    if (location.startsWith('/routines')) return 1;
    if (location.startsWith('/history')) return 2;
    if (location.startsWith('/profile')) return 3;
    if (location.startsWith('/exercises')) return 0;
    return 0;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = _currentIndex(context);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const AppBackground(),
          child,
        ],
      ),
      bottomNavigationBar: _GymBottomBar(
        currentIndex: index,
        onDestinationSelected: (i) => context.go(_routes[i]),
        onStartWorkout: () => _showStartWorkoutSheet(context, ref),
      ),
    );
  }

  Future<void> _showStartWorkoutSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final routines = await ref.read(routinesProvider.future);
    if (!context.mounted) return;

    if (routines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nejdříve vytvořte rutinu.')),
      );
      context.push('/routines/new');
      return;
    }

    final selected = await showModalBottomSheet<Routine>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _RoutinePickerSheet(routines: routines),
    );

    if (selected == null || !context.mounted) return;

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final startWorkout = await ref.read(startWorkoutProvider.future);
    final state = await startWorkout(userId: user.id, routine: selected);

    ref.read(activeWorkoutProvider.notifier).init(state);
    if (context.mounted) {
      context.push('/workout/${state.sessionId}');
    }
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

    return SafeArea(
      top: false,
      child: DecoratedBox(
        decoration: AppDecorations.navBar(isDark),
        child: SizedBox(
          height: 64,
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
    final color = selected
        ? AppColors.primary
        : (Theme.of(context).brightness == Brightness.dark
            ? AppColors.onBackground.withValues(alpha: 0.65)
            : AppColors.lightOnSurface);

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: selected
                    ? AppColors.primary.withValues(alpha: 0.18)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                height: 1,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterWorkoutSlot extends StatelessWidget {
  const _CenterWorkoutSlot({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: AppDecorations.accentGradient,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.accent.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Icon(
                LucideIcons.play,
                color: AppColors.onPrimary,
                size: 20,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Start',
              style: TextStyle(
                fontSize: 10,
                height: 1,
                fontWeight: FontWeight.w700,
                color: AppColors.accent,
              ),
            ),
          ],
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
                    decoration: BoxDecoration(
                      gradient: AppDecorations.accentGradient,
                      borderRadius: BorderRadius.circular(12),
                    ),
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
            ...routines.map(
              (r) => ListTile(
                leading: CircleAvatar(
                  backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                  child: const Icon(
                    LucideIcons.list,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ),
                title: Text(r.name),
                subtitle: Text('${r.exercises.length} cviků'),
                trailing: const Icon(LucideIcons.chevronRight, size: 18),
                onTap: () => Navigator.pop(context, r),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
