import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gym_log/presentation/providers/dependency_providers.dart';
import 'package:gym_log/presentation/router/go_router_refresh.dart';
import 'package:gym_log/presentation/screens/auth/auth_loading_screen.dart';
import 'package:gym_log/presentation/screens/auth/login_screen.dart';
import 'package:gym_log/presentation/screens/auth/onboarding_screen.dart';
import 'package:gym_log/presentation/screens/auth/register_screen.dart';
import 'package:gym_log/presentation/screens/exercises/exercise_detail_screen.dart';
import 'package:gym_log/presentation/screens/exercises/exercises_screen.dart';
import 'package:gym_log/presentation/screens/history/history_screen.dart';
import 'package:gym_log/presentation/screens/history/session_detail_screen.dart';
import 'package:gym_log/presentation/screens/home/home_screen.dart';
import 'package:gym_log/presentation/screens/profile/profile_screen.dart';
import 'package:gym_log/presentation/screens/routines/exercise_picker_screen.dart';
import 'package:gym_log/presentation/screens/routines/routine_detail_screen.dart';
import 'package:gym_log/presentation/screens/routines/routine_editor_screen.dart';
import 'package:gym_log/presentation/screens/routines/routines_screen.dart';
import 'package:gym_log/presentation/screens/workout/active_workout_screen.dart';
import 'package:gym_log/presentation/widgets/main_shell.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Returns true if user still has auto-generated username from signup trigger.
bool needsOnboarding(String? username) {
  if (username == null || username.isEmpty) return true;
  return username.startsWith('user_');
}

/// Cached onboarding requirement to avoid async redirects.
final onboardingRequiredProvider = FutureProvider<bool>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return false;
  final profile = await ref.read(profileRepositoryProvider).getProfile(user.id);
  return needsOnboarding(profile?.username);
});

/// GoRouter provider with auth guards and refresh on auth changes.
final routerProvider = Provider<GoRouter>((ref) {
  final authRepo = ref.watch(authRepositoryProvider);
  final refreshListenable = GoRouterRefreshStream(authRepo.userChanges);
  ref
    ..onDispose(refreshListenable.dispose)
    // Re-run redirects when onboarding status is resolved.
    ..listen(onboardingRequiredProvider, (_, __) {
      refreshListenable.refresh();
    });

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: authRepo.isAuthenticated ? '/loading' : '/login',
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final isLoggedIn = authRepo.isAuthenticated;
      final location = state.matchedLocation;

      // Not logged in — only auth screens allowed.
      if (!isLoggedIn) {
        if (location == '/login' || location == '/register') return null;
        return '/login';
      }

      // Logged in — resolve onboarding before main app.
      final onboarding = ref.read(onboardingRequiredProvider);
      if (onboarding.isLoading) {
        return location == '/loading' ? null : '/loading';
      }

      final needsSetup = onboarding.value ?? false;
      if (needsSetup) {
        return location == '/onboarding' ? null : '/onboarding';
      }

      if (location == '/login' ||
          location == '/register' ||
          location == '/onboarding' ||
          location == '/loading') {
        return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/loading',
        builder: (context, state) => const AuthLoadingScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/workout/:sessionId',
        builder: (context, state) {
          final sessionId = state.pathParameters['sessionId']!;
          return ActiveWorkoutScreen(sessionId: sessionId);
        },
      ),
      GoRoute(
        path: '/pick-exercise',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ExercisePickerScreen(),
      ),
      // Detail cviku z rutiny, tréninku a historie — přes celou obrazovku,
      // aby šel otevřít i z běžícího tréninku mimo spodní lištu.
      GoRoute(
        path: '/exercise/:exerciseId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => ExerciseDetailScreen(
          exerciseId: state.pathParameters['exerciseId']!,
        ),
      ),
      // Detail tréninku nad celou obrazovkou pro místa mimo spodní lištu
      // (historie cviku na `/exercise/:id`). Push shellové `/history/:id`
      // z kořenové trasy by založil druhou kopii shellu se stejným
      // GlobalKey navigátoru.
      GoRoute(
        path: '/session/:sessionId',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => SessionDetailScreen(
          sessionId: state.pathParameters['sessionId']!,
        ),
      ),
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: HomeScreen(),
            ),
          ),
          GoRoute(
            path: '/routines',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: RoutinesScreen(),
            ),
            routes: [
              GoRoute(
                path: 'new',
                parentNavigatorKey: _rootNavigatorKey,
                builder: (context, state) => const RoutineEditorScreen(),
              ),
              GoRoute(
                path: ':id',
                builder: (context, state) {
                  final id = state.pathParameters['id']!;
                  return RoutineDetailScreen(routineId: id);
                },
                routes: [
                  GoRoute(
                    path: 'edit',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final id = state.pathParameters['id']!;
                      return RoutineEditorScreen(routineId: id);
                    },
                  ),
                ],
              ),
            ],
          ),
          GoRoute(
            path: '/history',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: HistoryScreen(),
            ),
            routes: [
              GoRoute(
                path: ':sessionId',
                builder: (context, state) {
                  final id = state.pathParameters['sessionId']!;
                  return SessionDetailScreen(sessionId: id);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/exercises',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ExercisesScreen(),
            ),
            routes: [
              GoRoute(
                path: ':exerciseId',
                builder: (context, state) {
                  final id = state.pathParameters['exerciseId']!;
                  return ExerciseDetailScreen(exerciseId: id);
                },
              ),
            ],
          ),
          GoRoute(
            path: '/profile',
            pageBuilder: (context, state) => const NoTransitionPage(
              child: ProfileScreen(),
            ),
          ),
        ],
      ),
    ],
  );
});
