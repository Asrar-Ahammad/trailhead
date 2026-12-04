import '../../domain/history_use_case_route_analytics.dart';
import '../../data/history_mapper_route_metrics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_point_isar.dart';
import 'package:trailhead_mobile/features/history/presentation/widgets/run_metric_chart.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import '../../../run_tracking/domain/run_tracking_use_case_calculations.dart';

class RunChartsSection extends StatelessWidget {
  final RunIsar run;
  final List<RunPointIsar> points;

  const RunChartsSection({super.key, required this.run, required this.points});

  @override
  Widget build(BuildContext context) {
    final useMiles = context.watch<DistanceUnitCubit>().state;
    if (points.isEmpty) return const SizedBox.shrink();
    final distance = run.distanceM;
    final hasPace = distance == null || TrackingCalcs.canCalculatePace(distance);

    final colors = Theme.of(context).extension<AppColors>()!;

    final analytics = analyzeRoute(
      points.map(toRouteMetricPoint).toList(),
      storedPace: run.avgPaceSPerKm,
      storedCadence: run.avgCadenceSpm,
      storedElevation: run.elevationGainM,
      startTime: run.startTime,
      endTime: run.endTime,
      durationS: run.durationS,
      distanceM: run.distanceM,
    );
    List<ChartDataPoint> chart(List<RouteChartPoint> samples) =>
        samples.map((point) => ChartDataPoint(point.x, point.y)).toList();
    final paceData = chart(analytics.pace);
    final cadenceData = chart(analytics.cadence);
    final elevationData = chart(analytics.elevation);
    final (
      :avgPace,
      :avgCadence,
      :elevationGain,
      :maxElevation,
      :maxCadence,
      fastestPace: fastestPaceSPerKm,
      elapsedPace: elapsedPaceSPerKm,
      elapsedTime: elapsedTimeS,
      pace: _,
      cadence: _,
      elevation: _,
    ) = analytics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasPace && paceData.isNotEmpty)
          _buildMetric(
            colors: colors,
            title: 'Pace',
            type: MetricType.pace,
            data: paceData,
            color: Colors.blueAccent,
            average: avgPace > 0 ? avgPace : null,
            stats: [
              ('Avg Pace', avgPace > 0 ? _formatPace(avgPace, useMiles) : '--'),
              (
                'Moving Time',
                run.durationS != null
                    ? RunFormatUtils.formatDuration(run.durationS!)
                    : '--',
              ),
              (
                'Avg Elapsed Pace',
                elapsedPaceSPerKm > 0
                    ? _formatPace(elapsedPaceSPerKm, useMiles)
                    : '--',
              ),
              (
                'Elapsed Time',
                elapsedTimeS > 0
                    ? RunFormatUtils.formatDuration(elapsedTimeS)
                    : '--',
              ),
              (
                'Fastest Split',
                fastestPaceSPerKm > 0
                    ? _formatPace(fastestPaceSPerKm, useMiles)
                    : '--',
              ),
            ],
          ),
        if (cadenceData.isNotEmpty)
          _buildMetric(
            colors: colors,
            title: 'Cadence',
            type: MetricType.cadence,
            data: cadenceData,
            color: Colors.pinkAccent,
            average: avgCadence > 0 ? avgCadence : null,
            stats: [
              ('Avg Cadence', avgCadence > 0 ? '${avgCadence.round()} spm' : '--'),
              ('Max Cadence', maxCadence > 0 ? '${maxCadence.round()} spm' : '--'),
            ],
          ),
        if (elevationData.isNotEmpty)
          _buildMetric(
            colors: colors,
            title: 'Elevation',
            type: MetricType.elevation,
            data: elevationData,
            color: Colors.grey.shade400,
            stats: [
              ('Elevation Gain', '${elevationGain.round()} m'),
              ('Max Elevation', maxElevation > -9999 ? '${maxElevation.round()} m' : '--'),
            ],
          ),
      ],
    );
  }

  Widget _buildMetric({
    required AppColors colors,
    required String title,
    required MetricType type,
    required List<ChartDataPoint> data,
    required Color color,
    required List<(String, String)> stats,
    double? average,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      RunMetricChart(
        title: title,
        type: type,
        data: data,
        color: color,
        average: average,
      ),
      for (final (label, value) in stats) ...[
        const SizedBox(height: 24),
        _buildStatListRow(colors, label, value),
      ],
      const SizedBox(height: 32),
    ],
  );

  Widget _buildStatListRow(AppColors colors, String label, String value) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      runSpacing: 4,
      spacing: 12,
      children: [
        Text(label, style: AppTextStyles.bodyLarge(color: colors.textPrimary)),
        Text(
          value,
          style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
        ),
      ],
    );
  }

  String _formatPace(double seconds, bool useMiles) =>
      '${RunFormatUtils.formatPaceSeconds(seconds, useMiles: useMiles)} /${RunFormatUtils.getUnitString(useMiles)}';
}
