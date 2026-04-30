import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ChartDatum {
  final String label;
  final double value;
  final Color color;
  const ChartDatum({required this.label, required this.value, required this.color});
}

/// Compact donut chart with a centred total. Pure CustomPainter — no deps.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.data,
    this.thickness = 14,
    this.size = 160,
    this.centerLabel,
    this.centerValue,
  });

  final List<ChartDatum> data;
  final double thickness;
  final double size;
  final String? centerLabel;
  final String? centerValue;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final total = data.fold<double>(0, (s, d) => s + d.value);

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _DonutPainter(data: data, thickness: thickness, total: total),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                centerValue ?? total.toInt().toString(),
                style: t.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                centerLabel ?? 'total',
                style: t.bodySmall?.copyWith(color: AppColors.textMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({required this.data, required this.thickness, required this.total});

  final List<ChartDatum> data;
  final double thickness;
  final double total;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = math.min(size.width, size.height) / 2 - thickness / 2;

    final track = Paint()
      ..color = AppColors.surfaceAlt
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.butt;
    canvas.drawCircle(center, radius, track);

    if (total <= 0) return;

    double start = -math.pi / 2;
    const gap = 0.018; // small gap between segments
    for (final d in data) {
      if (d.value <= 0) continue;
      final sweep = (d.value / total) * 2 * math.pi - gap;
      if (sweep <= 0) continue;
      final paint = Paint()
        ..color = d.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        start,
        sweep,
        false,
        paint,
      );
      start += sweep + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.data != data || oldDelegate.total != total;
}

/// Horizontal bar list with right-aligned counts. Used for "tasks per project".
class HBarList extends StatelessWidget {
  const HBarList({super.key, required this.data, this.maxRows = 6});
  final List<ChartDatum> data;
  final int maxRows;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (data.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'No data yet',
            style: t.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
        ),
      );
    }
    final sorted = [...data]..sort((a, b) => b.value.compareTo(a.value));
    final display = sorted.take(maxRows).toList();
    final maxValue = display.first.value <= 0 ? 1.0 : display.first.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final d in display)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        d.label,
                        style: t.bodySmall?.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      d.value.toInt().toString(),
                      style: t.bodySmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Stack(
                    children: [
                      Container(height: 8, color: AppColors.surfaceAlt),
                      FractionallySizedBox(
                        widthFactor: (d.value / maxValue).clamp(0.04, 1.0),
                        child: Container(height: 8, color: d.color),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Sparkline-style bar chart for daily counts (e.g., "tasks completed this week").
class MiniBarChart extends StatelessWidget {
  const MiniBarChart({
    super.key,
    required this.values,
    required this.labels,
    this.barColor = AppColors.primary,
    this.height = 120,
  });

  final List<double> values;
  final List<String> labels;
  final Color barColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    assert(values.length == labels.length);
    final t = Theme.of(context).textTheme;
    final maxV = values.fold<double>(0, math.max);
    final hasData = maxV > 0;

    return SizedBox(
      height: height,
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < values.length; i++) ...[
                  Expanded(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: hasData ? values[i] / maxV : 0),
                      duration: Duration(milliseconds: 350 + i * 40),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, __) => Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: double.infinity,
                          height: (height - 24) * (v.isNaN ? 0 : v).clamp(0.02, 1.0),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          decoration: BoxDecoration(
                            color: barColor.withOpacity(values[i] == 0 ? 0.10 : 0.85),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final l in labels)
                Expanded(
                  child: Text(
                    l,
                    style: t.labelSmall?.copyWith(
                      color: AppColors.textMuted,
                      fontSize: 10,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
