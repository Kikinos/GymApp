import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:gym_log/core/router/app_router.dart';
import 'package:gym_log/core/theme/app_theme.dart';
import 'package:gym_log/presentation/providers/routine_provider.dart';
import 'package:gym_log/presentation/providers/settings_provider.dart';

/// Root GymLog application widget.
class GymLogApp extends ConsumerWidget {
  const GymLogApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    ref.watch(routineSyncProvider);

    return MaterialApp.router(
      title: 'GymLog',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
