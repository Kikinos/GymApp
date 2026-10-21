import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../core/constants/app_strings.dart';
import '../../core/errors/auth_error_messages.dart';
import '../../core/errors/failures.dart';

/// Chybový stav obrazovky se srozumitelnou hláškou a tlačítkem Zkusit znovu.
///
/// Technický detail výjimky patří do logu, ne na obrazovku — uživateli nic
/// neřekne a útočníkovi prozradí strukturu databáze.
class ErrorView extends StatelessWidget {
  const ErrorView({
    this.error,
    this.stackTrace,
    this.onRetry,
    this.compact = false,
    super.key,
  });

  final Object? error;
  final StackTrace? stackTrace;
  final VoidCallback? onRetry;

  /// Zhuštěná podoba do vnořených sekcí (bez ikony a velkých rozestupů).
  final bool compact;

  /// Přeloží výjimku na větu pro uživatele.
  static String messageFor(Object? error) {
    if (error is Failure) return error.message;
    if (error == null) return AppStrings.errorGeneric;
    final raw = error.toString();
    return isNetworkErrorMessage(raw)
        ? AppStrings.errorNoConnection
        : AppStrings.errorGeneric;
  }

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      developer.log('Screen error', error: error, stackTrace: stackTrace);
    }
    final message = messageFor(error);
    final theme = Theme.of(context);

    if (compact) {
      return Row(
        children: [
          Expanded(
            child: Text(message, style: theme.textTheme.bodySmall),
          ),
          if (onRetry != null)
            TextButton(
              onPressed: onRetry,
              child: const Text(AppStrings.retry),
            ),
        ],
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.wifiOff,
              size: 32,
              color: theme.colorScheme.onSurface,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: onRetry,
                child: const Text(AppStrings.retry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
