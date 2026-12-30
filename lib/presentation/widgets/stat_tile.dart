import 'package:flutter/material.dart';
import 'package:gym_log/core/constants/app_colors.dart';

/// Jedna hodnota ve statistikách: velké číslo s jednotkou a popisek.
///
/// Na úvodní obrazovce je zarovnaná vlevo, v profilu [centered] na střed
/// (o něco menší písmo, protože jsou vedle sebe čtyři).
class StatTile extends StatelessWidget {
  const StatTile({
    required this.value,
    required this.label,
    this.unit,
    this.highlighted = false,
    this.centered = false,
    super.key,
  });

  final String value;
  final String label;
  final String? unit;

  /// Hodnota v barvě akcentu (např. počet rekordů).
  final bool highlighted;
  final bool centered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final align = centered ? TextAlign.center : TextAlign.start;

    return Padding(
      padding: centered
          ? const EdgeInsets.symmetric(vertical: 16, horizontal: 8)
          : const EdgeInsets.fromLTRB(14, 16, 10, 16),
      child: Column(
        crossAxisAlignment:
            centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
        children: [
          // Delší hodnota (objem, čas) se v úzké dlaždici zmenší,
          // místo aby se zalomila nebo přetekla.
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment:
                centered ? Alignment.center : AlignmentDirectional.centerStart,
            child: Text.rich(
              TextSpan(
                text: value,
                children: [
                  if (unit != null)
                    TextSpan(
                      text: centered ? ' $unit' : unit,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(fontSize: centered ? 13 : 14),
                    ),
                ],
              ),
              textAlign: align,
              style: theme.textTheme.titleLarge?.copyWith(
                fontSize: centered ? 23 : 24,
                letterSpacing: -0.5,
                color: highlighted ? AppColors.readableAccent(isDark) : null,
              ),
              maxLines: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: align,
            style: theme.textTheme.labelSmall
                ?.copyWith(fontSize: centered ? 9 : 10),
          ),
        ],
      ),
    );
  }
}
