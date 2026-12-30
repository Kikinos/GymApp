import 'package:flutter/material.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/core/utils/password_policy.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Checklist požadavků na heslo, který se odškrtává během psaní.
///
/// Splněný požadavek má zelenou fajfku. Nesplněný je šedý kroužek, po
/// pokusu o odeslání ([highlightUnmet]) červený křížek.
class PasswordChecklist extends StatelessWidget {
  const PasswordChecklist({
    required this.password,
    this.highlightUnmet = false,
    super.key,
  });

  final String password;
  final bool highlightUnmet;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final rule in PasswordRule.values)
          _RuleRow(
            label: rule.label,
            met: rule.isMetBy(password),
            highlightUnmet: highlightUnmet,
          ),
      ],
    );
  }
}

class _RuleRow extends StatelessWidget {
  const _RuleRow({
    required this.label,
    required this.met,
    required this.highlightUnmet,
  });

  final String label;
  final bool met;
  final bool highlightUnmet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final failed = !met && highlightUnmet;

    final color = met
        ? AppColors.readableAccent(isDark)
        : failed
            ? theme.colorScheme.error
            : (isDark ? AppColors.dim : AppColors.lightDim);
    final icon = met
        ? LucideIcons.checkCircle2
        : failed
            ? LucideIcons.xCircle
            : LucideIcons.circle;

    return Semantics(
      label: '$label: ${met ? 'splněno' : 'nesplněno'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(icon, key: ValueKey(icon), size: 16, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: met || failed ? color : null,
                  fontWeight: met ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
