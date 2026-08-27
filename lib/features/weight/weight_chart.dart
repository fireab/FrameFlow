import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class WeightPoint {
  final DateTime date;
  final double value; // already converted to the display unit
  const WeightPoint({required this.date, required this.value});
}

/// Hand-drawn line chart (no charting package) matching the app's existing
/// pattern of building its own small visualizations — the milestone ring's
/// `SweepGradient` and the compare slider's `LayoutBuilder`/`GestureDetector`
/// pair — rather than pulling in a dependency for one line series.
class WeightChart extends StatelessWidget {
  final List<WeightPoint> points; // chronological ascending
  final String unit;

  const WeightChart({super.key, required this.points, required this.unit});

  @override
  Widget build(BuildContext context) {
    if (points.length < 2) {
      return SizedBox(
        height: 140,
        child: Center(
          child: Text(
            points.isEmpty
                ? 'Log your first weight to start the chart'
                : 'Log one more entry to see your trend',
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 12.5,
              color: AppColors.inkFaint,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 140,
      width: double.infinity,
      child: CustomPaint(painter: _WeightChartPainter(points: points)),
    );
  }
}

class _WeightChartPainter extends CustomPainter {
  final List<WeightPoint> points;
  _WeightChartPainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    final values = points.map((p) => p.value).toList();
    var minV = values.reduce((a, b) => a < b ? a : b);
    var maxV = values.reduce((a, b) => a > b ? a : b);
    if (maxV - minV < 1) {
      // A flat or near-flat series would otherwise collapse to a
      // horizontal line hugging the top/bottom edge.
      final mid = (minV + maxV) / 2;
      minV = mid - 0.5;
      maxV = mid + 0.5;
    }
    final span = maxV - minV;
    final topPad = 10.0;
    final bottomPad = 10.0;
    final plotHeight = size.height - topPad - bottomPad;

    Offset offsetFor(int i) {
      final x = points.length == 1
          ? size.width / 2
          : size.width * i / (points.length - 1);
      final y = topPad + plotHeight * (1 - (values[i] - minV) / span);
      return Offset(x, y);
    }

    final linePath = Path()..moveTo(offsetFor(0).dx, offsetFor(0).dy);
    for (var i = 1; i < points.length; i++) {
      final o = offsetFor(i);
      linePath.lineTo(o.dx, o.dy);
    }

    final fillPath = Path.from(linePath)
      ..lineTo(offsetFor(points.length - 1).dx, size.height)
      ..lineTo(offsetFor(0).dx, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.accent.withValues(alpha: 0.16),
            AppColors.accent.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(0, 0, size.width, size.height)),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    for (var i = 0; i < points.length; i++) {
      final o = offsetFor(i);
      canvas.drawCircle(o, 3, Paint()..color = Colors.white);
      canvas.drawCircle(
        o,
        3,
        Paint()
          ..color = AppColors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _WeightChartPainter oldDelegate) =>
      oldDelegate.points != points;
}
