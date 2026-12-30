import 'package:flutter/material.dart';

import 'package:gym_log/core/constants/app_colors.dart';

/// Nadpis s limetkovou tečkou na konci („Rutiny.").
class DotTitle extends StatelessWidget {
  const DotTitle(
    this.text, {
    this.fontSize = 36,
    super.key,
  });

  final String text;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Text.rich(
      TextSpan(
        text: text,
        children: [
          TextSpan(
            text: '.',
            style: TextStyle(color: AppColors.readableAccent(isDark)),
          ),
        ],
      ),
      style: theme.textTheme.displayLarge?.copyWith(
        fontSize: fontSize,
        height: 1.06,
        letterSpacing: -0.8,
      ),
    );
  }
}

/// Prostrkaný popisek sekce verzálkami („POSLEDNÍ TRÉNINK").
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    required this.title,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(fontSize: 10),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 3),
                  Text(subtitle!, style: theme.textTheme.bodySmall),
                ],
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Karta podle designu: povrch, tenký okraj, zaoblení 20.
///
/// [highlighted] zvýrazní okraj akcentem (rozbalený trénink, rekord).
class AppCard extends StatelessWidget {
  const AppCard({
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.highlighted = false,
    this.onTap,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool highlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(20);
    final border = highlighted
        ? AppColors.readableAccent(isDark)
        : (isDark ? AppColors.outline : AppColors.lightOutline);

    return Material(
      color: isDark ? AppColors.surface : AppColors.lightSurface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: border),
      ),
      shadowColor: const Color(0x14101410),
      elevation: isDark ? 0 : 1,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Horní lišta hlavních obrazovek: velký nadpis s tečkou, bez pozadí.
class GymAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GymAppBar({
    required this.title,
    this.actions,
    super.key,
  });

  final String title;
  final List<Widget>? actions;

  @override
  Size get preferredSize => const Size.fromHeight(76);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      toolbarHeight: 76,
      titleSpacing: 20,
      title: DotTitle(title),
      actions: [
        ...?actions,
        const SizedBox(width: 12),
      ],
    );
  }
}
