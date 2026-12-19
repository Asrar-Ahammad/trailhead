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

typedef _DistanceScale = ({
  double intervalKm,
  double factorFromKm,
  String unitLabel,
  int decimals,
});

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

  double _plotValue(double value) =>
      widget.type == MetricType.pace ? -value : value;

  _DistanceScale _distanceScale(double minX, double maxX, bool useMiles) {
    final spanKm = maxX - minX;
    final useMeters = !useMiles && spanKm < 1.0;
    final factorFromKm = useMeters ? 1000.0 : (useMiles ? 1 / 1.60934 : 1.0);
    final unitLabel = useMeters ? 'm' : RunFormatUtils.getUnitString(useMiles);

    final spanDisplay = spanKm * factorFromKm;
    if (spanDisplay <= 0) {
      return (
        intervalKm: 1.0 / factorFromKm,
        factorFromKm: factorFromKm,
        unitLabel: unitLabel,
        decimals: useMeters ? 0 : 1,
      );
    }

    final raw = spanDisplay / 5;
    final magnitude = pow(10, (log(raw) / ln10).floor()).toDouble();
    final normalized = raw / magnitude;
    final niceStep = normalized <= 1
        ? magnitude
        : normalized <= 2
        ? 2 * magnitude
        : normalized <= 5
        ? 5 * magnitude
        : 10 * magnitude;

    final decimals = useMeters || niceStep >= 1
        ? 0
        : niceStep >= 0.1
        ? 1
        : 2;

    return (
      intervalKm: niceStep / factorFromKm,
      factorFromKm: factorFromKm,
      unitLabel: unitLabel,
      decimals: decimals,
    );
  }

  String _formatAxisDistance(double valueKm, _DistanceScale scale) {
    final value = valueKm * scale.factorFromKm;
    final number = scale.decimals == 0
        ? value.round().toString()
        : value
              .toStringAsFixed(scale.decimals)
              .replaceFirst(RegExp(r'\.?0+$'), '');
    return '$number ${scale.unitLabel}';
  }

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
    final spots = [
      for (final point in widget.data)
        if (point.x.isFinite && point.x >= 0 && point.y.isFinite)
          FlSpot(point.x, _plotValue(point.y)),
    ];
    if (spots.isEmpty) return const SizedBox.shrink();

    final useMiles = context.watch<DistanceUnitCubit>().state;
    final average = widget.average;
    final plottedAverage = average != null && average.isFinite
        ? _plotValue(average)
        : null;
    final yValues = [
      for (final spot in spots) spot.y,
      if (plottedAverage != null) plottedAverage,
    ];
    final minY = yValues.reduce(min);
    final maxY = yValues.reduce(max);
    // Elevation can be below sea level. Pad the signed range as drawn.
    final yPadding = max((maxY - minY) * 0.1, 1.0);

    final minX = spots.map((spot) => spot.x).reduce(min);
    final maxX = spots.map((spot) => spot.x).reduce(max);
    final xPadding = max((maxX - minX) * 0.04, 0.02);
    final chartMinX = max(0.0, minX - xPadding);
    final chartMaxX = maxX + xPadding;
    final distanceScale = _distanceScale(chartMinX, chartMaxX, useMiles);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Title
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                widget.title,
                style: AppTextStyles.headline(
                  color: colors.textPrimary,
                ).copyWith(fontSize: 20),
              ),
            ),
            const SizedBox(width: 8),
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
          height: 216,
          padding: const EdgeInsets.fromLTRB(8, 36, 16, 12),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.surfaceRaised,
            borderRadius: BorderRadius.circular(12),
          ),
          child: LineChart(
            LineChartData(
              clipData: const FlClipData.all(),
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
              minX: chartMinX,
              maxX: chartMaxX,
              minY: minY - yPadding,
              maxY: maxY + yPadding,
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
                    reservedSize: 60,
                    minIncluded: false,
                    maxIncluded: false,
                    getTitlesWidget: (value, meta) {
                      if (value == meta.max || value == meta.min) return const SizedBox.shrink();
                      
                      String text;
                      if (widget.type == MetricType.pace) {
                        final seconds = (-value).round();
                        final m = seconds ~/ 60;
                        final s = seconds % 60;
                        text = '$m:${s.toString().padLeft(2, '0')} /km';
                      } else if (widget.type == MetricType.cadence) {
                        text = '${value.round()} spm';
                      } else {
                        text = '${value.round()} m';
                      }
                      return Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Text(
                          text,
                          maxLines: 1,
                          softWrap: false,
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
                    interval: distanceScale.intervalKm,
                    getTitlesWidget: (value, meta) {
                      if (value == meta.max || value == meta.min || value <= 0) {
                        return const SizedBox.shrink();
                      }
                      return SideTitleWidget(
                        meta: meta,
                        space: 6,
                        fitInside: SideTitleFitInsideData.fromTitleMeta(
                          meta,
                          distanceFromEdge: 0,
                        ),
                        child: Text(
                          _formatAxisDistance(value, distanceScale),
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
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  preventCurveOverShooting: true,
                  color: widget.color,
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: FlDotData(show: spots.length == 1),
                  belowBarData: BarAreaData(
                    show: true,
                    color: widget.color.withOpacity(0.15),
                  ),
                ),
              ],
              extraLinesData: plottedAverage != null ? ExtraLinesData(
                horizontalLines: [
                  HorizontalLine(
                    y: plottedAverage,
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
