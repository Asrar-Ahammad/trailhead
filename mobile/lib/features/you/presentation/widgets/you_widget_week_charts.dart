import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/stats/data/models/weekly_report_model.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Daily pace and cadence line charts for [WeekDetailsScreen], styled
/// exclusively with [AppColors] tokens and 1px hairline borders.
class WeekDailyCharts extends StatefulWidget {
  const WeekDailyCharts({
    super.key,
    required this.dailyStats,
    required this.colors,
  });

  final List<DailyStat> dailyStats;
  final AppColors colors;

  @override
  State<WeekDailyCharts> createState() => _WeekDailyChartsState();
}

class _WeekDailyChartsState extends State<WeekDailyCharts> {
  int? _touchedPaceIndex;
  int? _touchedCadenceIndex;

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  List<DailyStat> _aggregateByDay(List<DailyStat> stats) {
    final byDay = <int, List<DailyStat>>{};
    for (final stat in stats) {
      byDay.putIfAbsent(stat.day, () => []).add(stat);
    }
    return List<DailyStat>.generate(7, (i) {
      final dayNum = i + 1;
      final entries = byDay[dayNum] ?? const [];
      final paces = entries.where((e) => e.avgPace > 0).map((e) => e.avgPace);
      final cadences = entries
          .where((e) => e.avgCadence > 0)
          .map((e) => e.avgCadence);
      return DailyStat(
        day: dayNum,
        avgPace: paces.isEmpty
            ? 0
            : paces.reduce((a, b) => a + b) / paces.length,
        avgCadence: cadences.isEmpty
            ? 0
            : cadences.reduce((a, b) => a + b) / cadences.length,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final aggregated = _aggregateByDay(widget.dailyStats);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildPaceChart(aggregated),
        const SizedBox(height: 16),
        _buildCadenceChart(aggregated),
      ],
    );
  }

  Widget _buildPaceChart(List<DailyStat> sortedStats) {
    final colors = widget.colors;
    double maxY = 0;
    for (final stat in sortedStats) {
      final paceMin = stat.avgPace / 60;
      if (paceMin > maxY) maxY = paceMin;
    }
    if (maxY == 0) maxY = 10;

    final spots = List.generate(7, (index) {
      final dayNum = index + 1;
      final stat = sortedStats.firstWhere(
        (e) => e.day == dayNum,
        orElse: () => DailyStat(day: dayNum, avgPace: 0, avgCadence: 0),
      );
      return FlSpot(index.toDouble(), stat.avgPace / 60);
    }).where((spot) => spot.y > 0).toList();

    return _ChartCard(
      colors: colors,
      title: 'PACE (MIN/KM)',
      icon: PhosphorIcons.lightning,
      accentColor: colors.accent,
      child: LineChart(
        LineChartData(
          minX: -0.25,
          maxX: 6.25,
          minY: 0,
          maxY: maxY * 1.2,
          lineTouchData: _touchData(
            color: colors.accent,
            onIndexChanged: (i) => _touchedPaceIndex = i,
            currentIndex: () => _touchedPaceIndex,
            formatTooltip: (y) {
              final mins = y.floor();
              final secs = ((y - mins) * 60).round();
              return '$mins:${secs.toString().padLeft(2, '0')} /km';
            },
          ),
          titlesData: _titlesData(
            colors: colors,
            reservedLeft: 48,
            formatLeft: (value) {
              if (value == 0) return '';
              final mins = value.floor();
              final secs = ((value - mins) * 60).round();
              return '$mins:${secs.toString().padLeft(2, '0')}';
            },
          ),
          gridData: _gridData(colors),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: colors.accent,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: true),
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
      ),
    );
  }

  Widget _buildCadenceChart(List<DailyStat> sortedStats) {
    final colors = widget.colors;
    double maxY = 0;
    for (final stat in sortedStats) {
      if (stat.avgCadence > maxY) maxY = stat.avgCadence;
    }
    if (maxY == 0) maxY = 200;

    final spots = List.generate(7, (index) {
      final dayNum = index + 1;
      final stat = sortedStats.firstWhere(
        (e) => e.day == dayNum,
        orElse: () => DailyStat(day: dayNum, avgPace: 0, avgCadence: 0),
      );
      return FlSpot(index.toDouble(), stat.avgCadence);
    }).where((spot) => spot.y > 0).toList();

    const cadenceColor = Colors.pinkAccent;
    return _ChartCard(
      colors: colors,
      title: 'CADENCE (SPM)',
      icon: PhosphorIcons.chartLine,
      accentColor: cadenceColor,
      child: LineChart(
        LineChartData(
          minX: -0.25,
          maxX: 6.25,
          minY: 0,
          maxY: maxY * 1.2,
          lineTouchData: _touchData(
            color: cadenceColor,
            onIndexChanged: (i) => _touchedCadenceIndex = i,
            currentIndex: () => _touchedCadenceIndex,
            formatTooltip: (y) => '${y.round()} spm',
          ),
          titlesData: _titlesData(
            colors: colors,
            reservedLeft: 44,
            formatLeft: (value) => value == 0 ? '' : '${value.toInt()}',
          ),
          gridData: _gridData(colors),
          borderData: FlBorderData(show: false),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              color: cadenceColor,
              barWidth: 3,
              isStrokeCapRound: true,
              dotData: const FlDotData(show: true),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    cadenceColor.withValues(alpha: 0.22),
                    cadenceColor.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  LineTouchData _touchData({
    required Color color,
    required void Function(int?) onIndexChanged,
    required int? Function() currentIndex,
    required String Function(double y) formatTooltip,
  }) {
    return LineTouchData(
      touchCallback: (event, touchResponse) {
        if (touchResponse != null &&
            touchResponse.lineBarSpots != null &&
            touchResponse.lineBarSpots!.isNotEmpty) {
          final index = touchResponse.lineBarSpots![0].spotIndex;
          if (currentIndex() != index) {
            onIndexChanged(index);
            context.read<HapticsCubit>().lightImpact();
          }
        } else if (event is FlPanEndEvent ||
            event is FlPanCancelEvent ||
            (event is FlPointerHoverEvent &&
                touchResponse?.lineBarSpots == null)) {
          onIndexChanged(null);
        }
      },
      getTouchedSpotIndicator: (barData, spotIndexes) {
        return spotIndexes.map((_) {
          return TouchedSpotIndicatorData(
            FlLine(color: color, strokeWidth: 2),
            FlDotData(
              show: true,
              getDotPainter: (_, _, _, _) => FlDotCirclePainter(
                radius: 4,
                color: color,
                strokeWidth: 0,
              ),
            ),
          );
        }).toList();
      },
      touchTooltipData: LineTouchTooltipData(
        showOnTopOfTheChartBoxArea: true,
        fitInsideHorizontally: true,
        tooltipMargin: 8,
        getTooltipColor: (_) => color,
        getTooltipItems: (touchedSpots) {
          return touchedSpots.map((spot) {
            return LineTooltipItem(
              formatTooltip(spot.y),
              const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            );
          }).toList();
        },
      ),
    );
  }

  FlTitlesData _titlesData({
    required AppColors colors,
    required double reservedLeft,
    required String Function(double value) formatLeft,
  }) {
    return FlTitlesData(
      show: true,
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          interval: 1,
          reservedSize: 28,
          minIncluded: false,
          maxIncluded: false,
          getTitlesWidget: (value, meta) {
            if (value % 1 != 0) return const SizedBox.shrink();
            final idx = value.toInt();
            if (idx < 0 || idx >= 7) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(
                _days[idx],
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
          reservedSize: reservedLeft,
          maxIncluded: false,
          getTitlesWidget: (value, meta) {
            final label = formatLeft(value);
            if (label.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: Text(
                label,
                textAlign: TextAlign.right,
                style: AppTextStyles.label(color: colors.textSecondary).copyWith(
                  fontSize: 10,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            );
          },
        ),
      ),
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    );
  }

  FlGridData _gridData(AppColors colors) {
    return FlGridData(
      show: true,
      drawVerticalLine: false,
      getDrawingHorizontalLine: (_) => FlLine(
        color: colors.border.withValues(alpha: 0.7),
        strokeWidth: 1,
        dashArray: [4, 4],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.colors,
    required this.title,
    required this.icon,
    required this.accentColor,
    required this.child,
  });

  final AppColors colors;
  final String title;
  final IconData icon;
  final Color accentColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 240,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.6),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accentColor, size: 15),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title,
                  style: AppTextStyles.labelCaps(
                    color: colors.textSecondary,
                  ).copyWith(fontSize: 11),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Expanded(child: child),
        ],
      ),
    );
  }
}
