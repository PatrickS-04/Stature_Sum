import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

// ------------------------------------------------------------------ donut

class DonutPainter extends CustomPainter {
  DonutPainter({
    required this.values,
    required this.colors,
    required this.progress,
    this.trackColor = Colors.white10,
  });

  final List<double> values;
  final List<Color> colors;
  final double progress;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.16;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - stroke / 2,
    );
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = trackColor;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);

    final total = values.fold(0.0, (a, b) => a + b);
    if (total <= 0) return;

    final gap = values.length > 1 ? 0.05 : 0.0;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      final full = values[i] / total * math.pi * 2;
      final sweep = full * progress;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = colors[i];
      final drawn = math.max(0.0, sweep - gap * progress);
      if (drawn > 0) {
        canvas.drawArc(rect, start + gap * progress / 2, drawn, false, paint);
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant DonutPainter old) => true;
}

// ------------------------------------------------------------------ trend

enum TrendRange {
  month('1M', 30),
  quarter('3M', 90),
  year('1Y', 365),
  all('All', null);

  const TrendRange(this.label, this.days);
  final String label;
  final int? days;
}

const double _padL = 10, _padR = 10, _padT = 14, _padB = 24;

class TrendPainter extends CustomPainter {
  TrendPainter({
    required this.points,
    required this.selected,
    required this.progress,
  });

  final List<Snapshot> points;
  final int? selected;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final w = size.width - _padL - _padR;
    final h = size.height - _padT - _padB;
    final t0 = points.first.at.millisecondsSinceEpoch;
    final t1 = points.last.at.millisecondsSinceEpoch;
    final span = math.max(1, t1 - t0);

    var minV = points.map((p) => p.value).reduce(math.min);
    var maxV = points.map((p) => p.value).reduce(math.max);
    if (maxV == minV) {
      minV -= 1;
      maxV += 1;
    }
    final pad = (maxV - minV) * 0.15;
    minV -= pad;
    maxV += pad;

    Offset at(int i) {
      final p = points[i];
      final x = points.length == 1
          ? _padL + w / 2
          : _padL + (p.at.millisecondsSinceEpoch - t0) / span * w;
      final y = _padT + (1 - (p.value - minV) / (maxV - minV)) * h;
      return Offset(x, y);
    }

    final grid = Paint()
      ..color = Colors.white10
      ..strokeWidth = 1;
    for (var k = 0; k < 3; k++) {
      final y = _padT + h * k / 2;
      canvas.drawLine(Offset(_padL, y), Offset(_padL + w, y), grid);
    }

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * progress, size.height));

    if (points.length > 1) {
      final line = Path()..moveTo(at(0).dx, at(0).dy);
      for (var i = 1; i < points.length; i++) {
        line.lineTo(at(i).dx, at(i).dy);
      }
      final fill = Path.from(line)
        ..lineTo(at(points.length - 1).dx, _padT + h)
        ..lineTo(at(0).dx, _padT + h)
        ..close();
      canvas.drawPath(
        fill,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.gold.withValues(alpha: 0.35),
              AppColors.gold.withValues(alpha: 0.0),
            ],
          ).createShader(Rect.fromLTWH(0, _padT, size.width, h)),
      );
      canvas.drawPath(
        line,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..color = AppColors.gold,
      );
    }

    if (points.length <= 40) {
      for (var i = 0; i < points.length; i++) {
        canvas.drawCircle(at(i), 3, Paint()..color = AppColors.gold);
      }
    }
    canvas.restore();

    final sel = selected ?? points.length - 1;
    if (sel >= 0 && sel < points.length) {
      final o = at(sel);
      canvas.drawLine(
        Offset(o.dx, _padT),
        Offset(o.dx, _padT + h),
        Paint()
          ..color = Colors.white24
          ..strokeWidth = 1,
      );
      canvas.drawCircle(o, 6, Paint()..color = AppColors.charcoal);
      canvas.drawCircle(
        o,
        6,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = AppColors.gold,
      );
    }

    void label(String text, double x, {bool alignRight = false}) {
      final tp = TextPainter(
        text: TextSpan(
          text: text,
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = alignRight ? x - tp.width : x;
      tp.paint(canvas, Offset(dx, size.height - _padB + 6));
    }

    if (points.length > 1) {
      label(dayLabel(points.first.at), _padL);
      label(dayLabel(points.last.at), size.width - _padR, alignRight: true);
    }
  }

  @override
  bool shouldRepaint(covariant TrendPainter old) => true;
}

class TrendChart extends StatefulWidget {
  const TrendChart({super.key, required this.state});
  final AppState state;

  @override
  State<TrendChart> createState() => _TrendChartState();
}

class _TrendChartState extends State<TrendChart> {
  TrendRange _range = TrendRange.all;
  int? _selected;

  List<Snapshot> _points() {
    final days = _range.days;
    final all = widget.state.snapshots;
    if (days == null) return all;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    return all.where((s) => s.at.isAfter(cutoff)).toList();
  }

  void _pick(double dx, double width, List<Snapshot> pts) {
    if (pts.length < 2) return;
    final t0 = pts.first.at.millisecondsSinceEpoch;
    final span = math.max(1, pts.last.at.millisecondsSinceEpoch - t0);
    final w = width - _padL - _padR;
    var best = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < pts.length; i++) {
      final x = _padL + (pts[i].at.millisecondsSinceEpoch - t0) / span * w;
      final d = (x - dx).abs();
      if (d < bestDist) {
        bestDist = d;
        best = i;
      }
    }
    setState(() => _selected = best);
  }

  @override
  Widget build(BuildContext context) {
    final pts = _points();
    final state = widget.state;
    final sel = (_selected != null && _selected! < pts.length)
        ? _selected!
        : pts.length - 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Net worth over time',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            for (final r in TrendRange.values)
              AppChip(
                label: r.label,
                selected: r == _range,
                onTap: () => setState(() {
                  _range = r;
                  _selected = null;
                }),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (pts.length < 2)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 28),
            child: Center(
              child: Text(
                'Your trend builds up as you use the app.\nCome back tomorrow to see the line grow.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54),
              ),
            ),
          )
        else ...[
          Text(
            '${dayLabel(pts[sel].at)}  \u00B7  ${state.fmt(pts[sel].value)}',
            style: moneyStyle(14, weight: FontWeight.w600, color: AppColors.gold),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 170,
            child: LayoutBuilder(
              builder: (context, c) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _pick(d.localPosition.dx, c.maxWidth, pts),
                onHorizontalDragUpdate: (d) =>
                    _pick(d.localPosition.dx, c.maxWidth, pts),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_range),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (context, p, _) => CustomPaint(
                    size: Size(c.maxWidth, 170),
                    painter: TrendPainter(
                      points: pts,
                      selected: _selected,
                      progress: p,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Includes deposits and withdrawals, not just investment growth.',
            style: TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ],
      ],
    );
  }
}
