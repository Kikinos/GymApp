import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gym_log/core/constants/app_colors.dart';
import 'package:gym_log/domain/entities/exercise_progress.dart';
import 'package:intl/intl.dart' show DateFormat;

/// Spojnicový graf progrese cviku v čase.
///
/// Kreslí se vlastním [CustomPainter]em, bez knihovny grafů: osa X je čas
/// (skutečné rozestupy mezi tréninky, ne pořadí), osa Y hodnota metriky.
/// Klepnutím nebo tažením se vybere nejbližší trénink a zobrazí se jeho
/// hodnota.
class ProgressChart extends StatefulWidget {
  const ProgressChart({
    required this.points,
    required this.formatValue,
    this.height = 180,
    super.key,
  });

  /// Body od nejstaršího; hodnoty už v jednotkách zobrazení.
  final List<ProgressPoint> points;

  /// Popisek hodnoty (např. „82,5 kg“).
  final String Function(double value) formatValue;
  final double height;

  @override
  State<ProgressChart> createState() => _ProgressChartState();
}

class _ProgressChartState extends State<ProgressChart> {
  int? _selected;

  @override
  void didUpdateWidget(covariant ProgressChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Jiná metrika nebo jednotky — výběr by ukazoval na jiný bod.
    if (!_samePoints(oldWidget.points, widget.points)) _selected = null;
  }

  /// Rodič skládá seznam bodů při každém sestavení znovu, proto se
  /// porovnává obsah, ne identita.
  static bool _samePoints(List<ProgressPoint> a, List<ProgressPoint> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].date != b[i].date || a[i].value != b[i].value) return false;
    }
    return true;
  }

  void _select(Offset position, Size size) {
    final points = widget.points;
    if (points.isEmpty) return;
    final layout = _ChartLayout(points, size);
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final d = (layout.xFor(points[i].date) - position.dx).abs();
      if (d < bestDistance) {
        bestDistance = d;
        best = i;
      }
    }
    if (best != _selected) setState(() => _selected = best);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final points = widget.points;
    final selected = _selected == null ? points.last : points[_selected!];
    final dateFormat = DateFormat('d. M. yyyy', 'cs');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Hodnota vybraného (jinak posledního) tréninku nad grafem.
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              widget.formatValue(selected.value),
              style: theme.textTheme.titleLarge?.copyWith(
                color: AppColors.readableAccent(isDark),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                dateFormat.format(selected.date.toLocal()),
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Semantics(
          label: _semanticSummary(dateFormat),
          excludeSemantics: true,
          child: SizedBox(
            height: widget.height,
            width: double.infinity,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final size = constraints.biggest;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _select(d.localPosition, size),
                  onHorizontalDragUpdate: (d) => _select(d.localPosition, size),
                  child: CustomPaint(
                    size: size,
                    painter: _ProgressPainter(
                      points: points,
                      selected: _selected,
                      line: AppColors.readableAccent(isDark),
                      grid: isDark ? AppColors.outline : AppColors.lightOutline,
                      background:
                          isDark ? AppColors.surface : AppColors.lightSurface,
                      labelStyle: theme.textTheme.bodySmall!.copyWith(
                        fontSize: 10,
                        color: isDark ? AppColors.dim : AppColors.lightDim,
                      ),
                      formatValue: widget.formatValue,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Text(
              dateFormat.format(points.first.date.toLocal()),
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
            ),
            const Spacer(),
            Text(
              dateFormat.format(points.last.date.toLocal()),
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
            ),
          ],
        ),
      ],
    );
  }

  /// Popis grafu pro čtečku obrazovky (graf sám čtečka nevidí).
  String _semanticSummary(DateFormat dateFormat) {
    final points = widget.points;
    final first = points.first;
    final last = points.last;
    final best = points.map((p) => p.value).reduce(math.max);
    return 'Graf progrese, ${points.length} tréninků. '
        'Od ${dateFormat.format(first.date.toLocal())}: '
        '${widget.formatValue(first.value)}, '
        'naposledy ${widget.formatValue(last.value)}, '
        'nejvíc ${widget.formatValue(best)}.';
  }
}

/// Převod dat a hodnot na souřadnice uvnitř plochy grafu.
class _ChartLayout {
  _ChartLayout(List<ProgressPoint> points, this.size)
      : _start = points.first.date,
        _span = points.last.date.difference(points.first.date) {
    final values = points.map((p) => p.value);
    var lo = values.reduce(math.min);
    var hi = values.reduce(math.max);
    // Rovná čára (jediný trénink nebo stejné hodnoty) se kreslí uprostřed.
    if (hi - lo < 1e-9) {
      lo -= 1;
      hi += 1;
    }
    // Rezerva nahoře a dole, aby body nebyly nalepené na okraji.
    final pad = (hi - lo) * 0.12;
    minValue = lo - pad;
    maxValue = hi + pad;
  }

  static const leftInset = 6.0;
  static const rightInset = 6.0;
  static const topInset = 8.0;
  static const bottomInset = 8.0;

  final Size size;
  final DateTime _start;
  final Duration _span;
  late final double minValue;
  late final double maxValue;

  double xFor(DateTime date) {
    final width = size.width - leftInset - rightInset;
    if (_span.inMilliseconds == 0) return leftInset + width / 2;
    final t = date.difference(_start).inMilliseconds / _span.inMilliseconds;
    return leftInset + t * width;
  }

  double yFor(double value) {
    final height = size.height - topInset - bottomInset;
    final t = (value - minValue) / (maxValue - minValue);
    return topInset + (1 - t) * height;
  }
}

class _ProgressPainter extends CustomPainter {
  _ProgressPainter({
    required this.points,
    required this.selected,
    required this.line,
    required this.grid,
    required this.background,
    required this.labelStyle,
    required this.formatValue,
  });

  final List<ProgressPoint> points;
  final int? selected;
  final Color line;
  final Color grid;
  final Color background;
  final TextStyle labelStyle;
  final String Function(double value) formatValue;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final layout = _ChartLayout(points, size);

    // Tři vodorovné linky mřížky s hodnotou u levého okraje.
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final value = layout.minValue +
          (layout.maxValue - layout.minValue) * (0.15 + 0.35 * i);
      final y = layout.yFor(value);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      final label = TextPainter(
        text: TextSpan(text: formatValue(value), style: labelStyle),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(2, y - label.height - 1));
    }

    final offsets = [
      for (final p in points) Offset(layout.xFor(p.date), layout.yFor(p.value)),
    ];

    // Plocha pod křivkou do průhledna.
    if (offsets.length > 1) {
      final area = Path()..moveTo(offsets.first.dx, size.height);
      for (final o in offsets) {
        area.lineTo(o.dx, o.dy);
      }
      area
        ..lineTo(offsets.last.dx, size.height)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [line.withValues(alpha: 0.22), line.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );

      final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (final o in offsets.skip(1)) {
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }

    // Body tréninků; vybraný (jinak poslední) zvýrazněný.
    final highlighted = selected ?? offsets.length - 1;
    if (selected != null) {
      final x = offsets[highlighted].dx;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        Paint()
          ..color = line.withValues(alpha: 0.35)
          ..strokeWidth = 1,
      );
    }
    for (var i = 0; i < offsets.length; i++) {
      final isHighlighted = i == highlighted;
      // U hodně tréninků by se body slily — kreslí se jen zvýrazněný.
      if (!isHighlighted && offsets.length > 40) continue;
      canvas
        ..drawCircle(
          offsets[i],
          isHighlighted ? 6 : 3.5,
          Paint()..color = background,
        )
        ..drawCircle(
          offsets[i],
          isHighlighted ? 4.5 : 2.5,
          Paint()..color = line,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressPainter old) =>
      old.points != points ||
      old.selected != selected ||
      old.line != line ||
      old.grid != grid ||
      old.labelStyle != labelStyle;
}
