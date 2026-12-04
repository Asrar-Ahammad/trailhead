import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'dart:math';

class ChartDataPoint {
  final double x; // Distance in km
  final double y; // Metric value (e.g. pace in seconds, elevation in m, cadence in spm)
  
  ChartDataPoint(this.x, this.y);
}

enum MetricType { pace, cadence, elevation }

class RunMetricChart extends StatefulWidget {
  final String title;
  final MetricType type;
  final List<ChartDataPoint> data;
  final Color color;
  final double? average;

  const RunMetricChart({
    super.key,
    required this.title,
    required this.type,
    required this.data,
    required this.color,
    this.average,
  });

  @override
  State<RunMetricChart> createState() => _RunMetricChartState();
}

class _RunMetricChartState extends State<RunMetricChart> {
  int? _lastTouchedIndex;

  String _getTooltipMessage(MetricType type) {
    switch (type) {
      case MetricType.pace:
        return 'Shows your speed in minutes per kilometer over the course of your activity.';
      case MetricType.cadence:
        return 'Shows your steps per minute throughout the activity.';
      case MetricType.elevation:
        return 'Shows the elevation profile of your route in meters.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    
    if (widget.data.isEmpty) {
      return const SizedBox.shrink();
    }

    // Process data to avoid infinite or NaN values
    final cleanData = widget.data.where((p) => p.y.isFinite && !p.y.isNaN).toList();
    if (cleanData.isEmpty) return const SizedBox.shrink();

    // Determine Y-axis bounds
    double minY = cleanData.map((e) => e.y).reduce(min);
    double maxY = cleanData.map((e) => e.y).reduce(max);
    
    if (widget.type == MetricType.pace) {
      // Invert pace so faster (lower seconds) is higher on the chart
      // We will plot negative values
      minY = -maxY;
      maxY = -cleanData.map((e) => e.y).reduce(min);
      
      // Add padding
      final yRange = max(maxY - minY, 1.0);
      minY = minY - yRange * 0.1;
      maxY = maxY + yRange * 0.1;
    } else {
      // Add padding to minY and maxY for visual breathing room
      final yRange = max(maxY - minY, 1.0);
      minY = max(0, minY - yRange * 0.1);
      maxY = maxY + yRange * 0.1;
    }

    final double minX = cleanData.first.x;
    final double maxX = cleanData.last.x;
    final xPadding = max((maxX - minX) * 0.04, 0.02);
    
    final List<FlSpot> spots = cleanData.map((p) {
      return FlSpot(p.x, widget.type == MetricType.pace ? -p.y : p.y);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Title
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              widget.title,
              style: AppTextStyles.headline(color: colors.textPrimary).copyWith(fontSize: 20),
            ),
            Tooltip(
              message: _getTooltipMessage(widget.type),
              triggerMode: TooltipTriggerMode.tap,
              showDuration: const Duration(seconds: 3),
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.all(12),
              textStyle: AppTextStyles.bodyMedium(color: colors.background),
              decoration: BoxDecoration(
                color: colors.textPrimary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(PhosphorIcons.info, color: colors.textSecondary, size: 20),
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Chart
        Container(
          height: 200,
          padding: const EdgeInsets.fromLTRB(8, 16, 16, 12),
          decoration: BoxDecoration(
            color: colors.surfaceRaised,
            borderRadius: BorderRadius.circular(12),
          ),
          child: LineChart(
            LineChartData(
              lineTouchData: LineTouchData(
                getTouchedSpotIndicator: (LineChartBarData barData, List<int> spotIndexes) {
                  return spotIndexes.map((index) {
                    return TouchedSpotIndicatorData(
                      FlLine(color: widget.color, strokeWidth: 2),
                      FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(radius: 4, color: widget.color, strokeWidth: 0),
                      ),
                    );
                  }).toList();
                },
                touchCallback: (FlTouchEvent event, LineTouchResponse? touchResponse) {
                  if (touchResponse?.lineBarSpots != null && touchResponse!.lineBarSpots!.isNotEmpty) {
                    final touchedIndex = touchResponse.lineBarSpots!.first.spotIndex;
                    if (_lastTouchedIndex != touchedIndex) {
                      _lastTouchedIndex = touchedIndex;
                      context.read<HapticsCubit>().lightImpact();
                    }
                  } else {
                    _lastTouchedIndex = null;
                  }
                },
                touchTooltipData: LineTouchTooltipData(
                  showOnTopOfTheChartBoxArea: true,
                  fitInsideHorizontally: true,
                  tooltipMargin: 8,
                  getTooltipColor: (touchedSpot) => widget.color.withOpacity(0.8),
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      String valStr;
                      if (widget.type == MetricType.pace) {
                        final seconds = (-spot.y).round();
                        final m = seconds ~/ 60;
                        final s = seconds % 60;
                        valStr = '$m:${s.toString().padLeft(2, '0')} /km';
                      } else if (widget.type == MetricType.cadence) {
                        valStr = '${spot.y.round()} spm';
                      } else {
                        valStr = '${spot.y.round()} m';
                      }
                      return LineTooltipItem(
                        valStr,
                        AppTextStyles.labelCaps(color: colors.background),
                      );
                    }).toList();
                  },
                ),
              ),
              minX: max(0, minX - xPadding),
              maxX: maxX + xPadding,
              minY: minY,
              maxY: maxY,
              gridData: FlGridData(
                show: true,
                drawVerticalLine: true,
                getDrawingHorizontalLine: (value) => FlLine(
                  color: colors.border.withOpacity(0.5),
                  strokeWidth: 1,
                ),
                getDrawingVerticalLine: (value) => FlLine(
                  color: colors.border.withOpacity(0.5),
                  strokeWidth: 1,
                ),
              ),
              titlesData: FlTitlesData(
                show: true,
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 48,
                    minIncluded: false,
                    maxIncluded: false,
                    getTitlesWidget: (value, meta) {
                      if (value == meta.max || value == meta.min) return const SizedBox.shrink();
                      
                      String text;
                      if (widget.type == MetricType.pace) {
                        final seconds = (-value).round();
                        final m = seconds ~/ 60;
                        final s = seconds % 60;
                        text = '$m:${s.toString().padLeft(2, '0')}';
                      } else {
                        text = value.round().toString();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Text(
                          text,
                          style: AppTextStyles.label(color: colors.textSecondary).copyWith(fontSize: 10),
                          textAlign: TextAlign.right,
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    minIncluded: false,
                    maxIncluded: false,
                    interval: max((maxX - minX) / 4, 0.5),
                    getTitlesWidget: (value, meta) {
                      if (value == meta.max || value == meta.min || value == 0) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(
                          RunFormatUtils.formatDistance(value * 1000, context.watch<DistanceUnitCubit>().state) + ' ' + RunFormatUtils.getUnitString(context.watch<DistanceUnitCubit>().state),
                          style: AppTextStyles.label(color: colors.textSecondary).copyWith(fontSize: 10),
                        ),
                      );
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  color: widget.color,
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(
                    show: true,
                    color: widget.color.withOpacity(0.15),
                  ),
                ),
              ],
              extraLinesData: widget.average != null ? ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: widget.type == MetricType.pace ? -widget.average! : widget.average!,
                    color: colors.textPrimary.withOpacity(0.6),
                    strokeWidth: 1.5,
                    dashArray: [4, 4],
                  ),
                ],
              ) : null,
            ),
          ),
        ),
      ],
    );
  }
}
