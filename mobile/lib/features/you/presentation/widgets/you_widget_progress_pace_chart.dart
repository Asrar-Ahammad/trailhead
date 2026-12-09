import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/you/domain/you_use_case_progress_analytics.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Line chart showing running pace progression across recent runs,
/// with best/average pace summary pills and interactive touch tooltips.
class YouProgressPaceChart extends StatelessWidget {
  const YouProgressPaceChart({
    super.key,
    required this.points,
    required this.useMiles,
  });

  final List<PaceTrendPoint> points;
  final bool useMiles;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final unit = RunFormatUtils.getUnitString(useMiles);

    double? bestPace;
    double? avgPace;
    if (points.isNotEmpty) {
      bestPace = points.map((p) => p.paceSPerKm).reduce((a, b) => a < b ? a : b);
      avgPace = points.map((p) => p.paceSPerKm).reduce((a, b) => a + b) /
          points.length;
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PACE PROGRESSION',
                      style: AppTextStyles.labelCaps(color: colors.accent),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Lower values indicate faster runs',
                      style: AppTextStyles.bodyMedium(
                        color: colors.textSecondary,
                      ).copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              if (bestPace != null && avgPace != null)
                Row(
                  children: [
                    _PacePill(
                      label: 'BEST',
                      value: RunFormatUtils.formatPaceSeconds(
                        bestPace,
                        useMiles: useMiles,
                      ),
                      tint: colors.success,
                      colors: colors,
                    ),
                    const SizedBox(width: 8),
                    _PacePill(
                      label: 'AVG',
                      value: RunFormatUtils.formatPaceSeconds(
                        avgPace,
                        useMiles: useMiles,
                      ),
                      tint: colors.textPrimary,
                      colors: colors,
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (points.length < 2)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'Record at least 2 runs in this period to view pace trends.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium(color: colors.textSecondary),
              ),
            )
          else
            SizedBox(
              height: 190,
              child: _buildLineChart(
                context,
                colors,
                unit,
                reduceMotion,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLineChart(
    BuildContext context,
    AppColors colors,
    String unit,
    bool reduceMotion,
  ) {
    final factor = useMiles ? 1.60934 : 1.0;
    final spots = List.generate(points.length, (i) {
      return FlSpot(i.toDouble(), points[i].paceSPerKm * factor);
    });

    double minY = spots.first.y;
    double maxY = spots.first.y;
    for (final s in spots) {
      if (s.y < minY) minY = s.y;
      if (s.y > maxY) maxY = s.y;
    }
    final pad = ((maxY - minY) * 0.2).clamp(15.0, 90.0);

    final visibleIndices = _visibleXIndices(points.length);

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: (points.length - 1).toDouble(),
        minY: (minY - pad).clamp(60.0, double.infinity),
        maxY: maxY + pad,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: colors.border.withValues(alpha: 0.6),
            strokeWidth: 1,
            dashArray: [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 16,
              getTitlesWidget: (_, _) => const SizedBox.shrink(),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: 1,
              getTitlesWidget: (value, meta) {
                if (value != value.roundToDouble()) {
                  return const SizedBox.shrink();
                }
                final idx = value.toInt();
                if (!visibleIndices.contains(idx)) {
                  return const SizedBox.shrink();
                }
                final label = MaterialLocalizations.of(
                  context,
                ).formatShortMonthDay(points[idx].date);
                return SideTitleWidget(
                  meta: meta,
                  space: 6,
                  fitInside: SideTitleFitInsideData.fromTitleMeta(
                    meta,
                    distanceFromEdge: 0,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: AppTextStyles.label(
                      color: colors.textSecondary,
                    ).copyWith(fontSize: 10),
                  ),
                );
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              getTitlesWidget: (value, meta) {
                if (value == meta.min || value == meta.max) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    RunFormatUtils.formatDuration(value.round()),
                    textAlign: TextAlign.right,
                    style: AppTextStyles.label(
                      color: colors.textSecondary,
                    ).copyWith(fontSize: 10),
                  ),
                );
              },
            ),
          ),
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => colors.surfaceRaised,
            getTooltipItems: (touchedSpots) {
              return touchedSpots.map((spot) {
                final idx = spot.spotIndex;
                final pt = points[idx];
                final pace = RunFormatUtils.formatPaceSeconds(
                  pt.paceSPerKm,
                  useMiles: useMiles,
                );
                final dist = RunFormatUtils.formatDistance(
                  pt.distanceM,
                  useMiles,
                );
                return LineTooltipItem(
                  '$pace /$unit\n$dist $unit',
                  AppTextStyles.label(color: colors.textPrimary),
                );
              }).toList(growable: false);
            },
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            curveSmoothness: 0.25,
            color: colors.accent,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: FlDotData(
              show: spots.length <= 12,
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                radius: 3,
                color: colors.accent,
                strokeWidth: 1.5,
                strokeColor: colors.surface,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  colors.accent.withValues(alpha: 0.22),
                  colors.accent.withValues(alpha: 0.0),
                ],
              ),
            ),
          ),
        ],
      ),
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 250),
    );
  }

  Set<int> _visibleXIndices(int count) {
    if (count <= 1) return {0};
    final firstDay = _dayOnly(points.first.date);
    final lastDay = _dayOnly(points.last.date);
    final result = <int>{0};
    if (lastDay != firstDay) {
      result.add(count - 1);
    }

    final middleCandidates = count <= 4
        ? [for (var i = 1; i < count - 1; i++) i]
        : count <= 6
            ? [count ~/ 2]
            : [
                ((count - 1) / 3).round(),
                (((count - 1) * 2) / 3).round(),
              ];

    var prevDay = firstDay;
    for (final idx in middleCandidates) {
      final day = _dayOnly(points[idx].date);
      if (day != prevDay && day != lastDay) {
        result.add(idx);
        prevDay = day;
      }
    }
    return result;
  }

  DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
}

class _PacePill extends StatelessWidget {
  const _PacePill({
    required this.label,
    required this.value,
    required this.tint,
    required this.colors,
  });

  final String label;
  final String value;
  final Color tint;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            label,
            style: AppTextStyles.label(
              color: colors.textSecondary,
            ).copyWith(fontSize: 9),
          ),
          Text(
            value,
            style: AppTextStyles.bodyMediumBold(color: tint).copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
