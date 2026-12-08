import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/you/domain/you_use_case_progress_analytics.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

enum _VolumeMetric { distance, duration }

/// Interactive 12-week volume bar chart with Distance/Time toggle,
/// rolling average reference line, and tap-to-inspect week details.
class YouProgressVolumeChart extends StatefulWidget {
  const YouProgressVolumeChart({
    super.key,
    required this.buckets,
    required this.useMiles,
  });

  final List<WeeklyVolumeBucket> buckets;
  final bool useMiles;

  @override
  State<YouProgressVolumeChart> createState() => _YouProgressVolumeChartState();
}

class _YouProgressVolumeChartState extends State<YouProgressVolumeChart> {
  _VolumeMetric _metric = _VolumeMetric.distance;
  int? _selectedIndex;

  double _valueOf(WeeklyVolumeBucket bucket) {
    return switch (_metric) {
      _VolumeMetric.distance =>
        RunFormatUtils.distanceInUnit(bucket.distanceM, widget.useMiles),
      _VolumeMetric.duration => bucket.durationS / 60.0,
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final selectedIdx =
        (_selectedIndex != null && _selectedIndex! < widget.buckets.length)
            ? _selectedIndex!
            : widget.buckets.length - 1;
    final selectedBucket =
        widget.buckets.isNotEmpty ? widget.buckets[selectedIdx] : null;

    final values = widget.buckets.map(_valueOf).toList(growable: false);
    final avgValue = values.isEmpty
        ? 0.0
        : values.reduce((a, b) => a + b) / values.length;

    double maxY = _metric == _VolumeMetric.distance ? 10.0 : 60.0;
    for (final val in values) {
      if (val > maxY) maxY = val * 1.18;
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
                child: Text(
                  '12-WEEK VOLUME',
                  style: AppTextStyles.labelCaps(color: colors.accent),
                ),
              ),
              _MetricToggle(
                metric: _metric,
                colors: colors,
                reduceMotion: reduceMotion,
                onChanged: (next) {
                  context.read<HapticsCubit>().lightImpact();
                  setState(() => _metric = next);
                },
              ),
            ],
          ),
          if (selectedBucket != null) ...[
            const SizedBox(height: 12),
            _WeekInspectorBanner(
              bucket: selectedBucket,
              avgValue: avgValue,
              metric: _metric,
              useMiles: widget.useMiles,
              colors: colors,
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            height: 210,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxY,
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipItem: (_, _, _, _) => null,
                  ),
                  touchCallback: (event, response) {
                    if (!event.isInterestedForInteractions) return;
                    final idx = response?.spot?.touchedBarGroupIndex;
                    if (idx == null || idx == _selectedIndex) return;
                    context.read<HapticsCubit>().lightImpact();
                    setState(() => _selectedIndex = idx);
                  },
                ),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    if (avgValue > 0)
                      HorizontalLine(
                        y: avgValue,
                        color: colors.textSecondary.withValues(alpha: 0.5),
                        strokeWidth: 1.2,
                        dashArray: [5, 4],
                      ),
                  ],
                ),
                titlesData: FlTitlesData(
                  show: true,
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx < 0 || idx >= widget.buckets.length) {
                          return const SizedBox.shrink();
                        }
                        if (idx != 0 && idx != 4 && idx != 8 && idx != 11) {
                          return const SizedBox.shrink();
                        }
                        final d = widget.buckets[idx].weekStart;
                        final label = idx == widget.buckets.length - 1
                            ? 'This wk'
                            : MaterialLocalizations.of(
                                context,
                              ).formatShortMonthDay(d);
                        return SideTitleWidget(
                          meta: meta,
                          space: 6,
                          child: Text(
                            label,
                            maxLines: 1,
                            softWrap: false,
                            style: AppTextStyles.label(
                              color: idx == selectedIdx
                                  ? colors.textPrimary
                                  : colors.textSecondary,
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
                        if (value == meta.max || value == meta.min || value == 0) {
                          return const SizedBox.shrink();
                        }
                        final label = _metric == _VolumeMetric.distance
                            ? value.toStringAsFixed(0)
                            : '${value.round()}m';
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Text(
                            label,
                            textAlign: TextAlign.right,
                            style: AppTextStyles.label(
                              color: colors.textSecondary,
                            ).copyWith(fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                ),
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
                barGroups: List.generate(widget.buckets.length, (index) {
                  final isSelected = index == selectedIdx;
                  return BarChartGroupData(
                    x: index,
                    barRods: [
                      BarChartRodData(
                        toY: values[index],
                        color: isSelected
                            ? colors.accent
                            : colors.accent.withValues(alpha: 0.35),
                        width: 12,
                        borderRadius: BorderRadius.circular(100),
                      ),
                    ],
                  );
                }),
              ),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 250),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricToggle extends StatelessWidget {
  const _MetricToggle({
    required this.metric,
    required this.colors,
    required this.reduceMotion,
    required this.onChanged,
  });

  final _VolumeMetric metric;
  final AppColors colors;
  final bool reduceMotion;
  final ValueChanged<_VolumeMetric> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedText = isDark ? colors.background : colors.textPrimary;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pill('DIST', _VolumeMetric.distance, selectedText),
          _pill('TIME', _VolumeMetric.duration, selectedText),
        ],
      ),
    );
  }

  Widget _pill(String label, _VolumeMetric option, Color selectedText) {
    final active = metric == option;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => onChanged(option),
        child: AnimatedContainer(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: active ? colors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: AppTextStyles.label(
              color: active ? selectedText : colors.textSecondary,
            ).copyWith(fontSize: 11),
          ),
        ),
      ),
    );
  }
}

class _WeekInspectorBanner extends StatelessWidget {
  const _WeekInspectorBanner({
    required this.bucket,
    required this.avgValue,
    required this.metric,
    required this.useMiles,
    required this.colors,
  });

  final WeeklyVolumeBucket bucket;
  final double avgValue;
  final _VolumeMetric metric;
  final bool useMiles;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final unit = RunFormatUtils.getUnitString(useMiles);
    final distText =
        '${RunFormatUtils.formatDistance(bucket.distanceM, useMiles)} $unit';
    final paceText = bucket.avgPaceSPerKm != null
        ? '${RunFormatUtils.formatPaceSeconds(bucket.avgPaceSPerKm!, useMiles: useMiles)} /$unit'
        : '--:--';
    final avgLabel = metric == _VolumeMetric.distance
        ? '12w avg ${avgValue.toStringAsFixed(1)} $unit'
        : '12w avg ${avgValue.round()}m';
    final weekDate = MaterialLocalizations.of(
      context,
    ).formatShortMonthDay(bucket.weekStart);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'WEEK OF $weekDate'.toUpperCase(),
                  style: AppTextStyles.label(color: colors.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(
                  '$distText · ${bucket.activityCount} activities · $paceText',
                  style: AppTextStyles.bodyMediumBold(color: colors.textPrimary)
                      .copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
          ),
          Text(
            avgLabel,
            style: AppTextStyles.label(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }
}
