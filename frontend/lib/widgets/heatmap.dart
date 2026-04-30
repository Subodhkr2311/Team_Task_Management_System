import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ActivityHeatmap extends StatelessWidget {
  const ActivityHeatmap({
    super.key,
    required this.dailyCompletions,
    this.weeks = 8,
  });

  /// Map keyed by day-only DateTime (year/month/day) → completion count.
  final Map<DateTime, int> dailyCompletions;
  final int weeks;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final today = DateTime.now();
    final todayKey = DateTime(today.year, today.month, today.day);
    final maxCount = _maxCount(dailyCompletions);
    final total = dailyCompletions.values.fold<int>(0, (a, b) => a + b);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Completion activity',
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text(
                  '$total in last $weeks weeks',
                  style: t.bodySmall?.copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Each square is a day. Brighter = more tasks completed.',
              style: t.bodySmall?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                const cellGap = 4.0;
                const labelWidth = 26.0;
                final available = constraints.maxWidth - labelWidth;
                final cellSize =
                    ((available - (weeks - 1) * cellGap) / weeks).clamp(8.0, 18.0);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: labelWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: List.generate(7, (row) {
                          final showLabel = row == 1 || row == 3 || row == 5;
                          final label = showLabel ? _dayLabel(row) : '';
                          return SizedBox(
                            height: cellSize + cellGap,
                            child: Text(
                              label,
                              style: t.bodySmall?.copyWith(
                                fontSize: 10,
                                color: AppColors.textMuted,
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: List.generate(weeks, (col) {
                          // Column 0 is the oldest, column (weeks-1) is the newest (this week).
                          final weeksBack = weeks - 1 - col;
                          return Padding(
                            padding: EdgeInsets.only(
                              right: col == weeks - 1 ? 0 : cellGap,
                            ),
                            child: Column(
                              children: List.generate(7, (row) {
                                final cellDate = _cellDate(
                                  todayKey: todayKey,
                                  weeksBack: weeksBack,
                                  row: row,
                                );
                                if (cellDate == null) {
                                  return SizedBox(
                                    width: cellSize,
                                    height: cellSize + cellGap,
                                  );
                                }
                                final count = dailyCompletions[cellDate] ?? 0;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: cellGap),
                                  child: Tooltip(
                                    message:
                                        '${_formatDate(cellDate)} · $count completed',
                                    child: Container(
                                      width: cellSize,
                                      height: cellSize,
                                      decoration: BoxDecoration(
                                        color: _color(count, maxCount),
                                        borderRadius:
                                            BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'Less',
                  style: t.bodySmall?.copyWith(color: AppColors.textMuted, fontSize: 11),
                ),
                const SizedBox(width: 6),
                ...List.generate(5, (i) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: _legendColor(i),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  );
                }),
                const SizedBox(width: 6),
                Text(
                  'More',
                  style: t.bodySmall?.copyWith(color: AppColors.textMuted, fontSize: 11),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static int _maxCount(Map<DateTime, int> data) {
    var m = 0;
    for (final v in data.values) {
      if (v > m) m = v;
    }
    return m;
  }

  static DateTime? _cellDate({
    required DateTime todayKey,
    required int weeksBack,
    required int row,
  }) {
    // Anchor the latest column to the current week.
    // row 0 = Monday, row 6 = Sunday.
    final todayDow = (todayKey.weekday - 1) % 7; // 0..6
    final daysFromMondayThisWeek = todayDow;
    // Days subtract from today to reach (current week's Monday + row)
    // Then go further back by weeksBack * 7
    final offset = -daysFromMondayThisWeek + row + (-weeksBack * 7);
    final candidate = todayKey.add(Duration(days: offset));
    // Don't render future days within this week
    if (candidate.isAfter(todayKey)) return null;
    return DateTime(candidate.year, candidate.month, candidate.day);
  }

  static String _dayLabel(int row) {
    switch (row) {
      case 0:
        return 'Mon';
      case 1:
        return 'Tue';
      case 2:
        return 'Wed';
      case 3:
        return 'Thu';
      case 4:
        return 'Fri';
      case 5:
        return 'Sat';
      case 6:
        return 'Sun';
    }
    return '';
  }

  static String _formatDate(DateTime d) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[d.month - 1]} ${d.day}';
  }

  static Color _color(int count, int maxCount) {
    if (count <= 0) return AppColors.surfaceAlt;
    final m = maxCount <= 0 ? 1 : maxCount;
    final ratio = count / m;
    if (ratio <= 0.25) return _shadeAt(0.25);
    if (ratio <= 0.5) return _shadeAt(0.5);
    if (ratio <= 0.75) return _shadeAt(0.75);
    return _shadeAt(1.0);
  }

  static Color _legendColor(int i) {
    if (i == 0) return AppColors.surfaceAlt;
    return _shadeAt(i / 4);
  }

  /// Brass-amber → deepening tones, staying in palette.
  static Color _shadeAt(double t) {
    // From light brass to deep brass.
    const start = Color(0xFFF4DAB1); // pale brass
    const end = Color(0xFF8E5A1A);   // deep brass
    return Color.lerp(start, end, t.clamp(0.0, 1.0))!;
  }
}
