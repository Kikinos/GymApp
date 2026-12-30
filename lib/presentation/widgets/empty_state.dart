import 'package:flutter/material.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Prázdný stav seznamu: ikona v rámečku, zpráva, nápověda a akce.
///
/// Vzhledem odpovídá kartám aplikace — tmavá dlaždice s obrysem a ikonou
/// v barvě akcentu (dřív gradientový kroužek ze starého designu).
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.message,
    this.hint,
    this.icon,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String message;

  /// Doplňující věta pod zprávou (co udělat dál).
  final String? hint;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                color: isDark
                    ? AppColors.surfaceVariant
                    : AppColors.lightSurfaceVariant,
                border: Border.all(
                  color: isDark ? AppColors.outline : AppColors.lightOutline,
                ),
              ),
              child: Icon(
                icon ?? LucideIcons.dumbbell,
                size: 30,
                color: AppColors.readableAccent(isDark),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (hint != null) ...[
              const SizedBox(height: 6),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
