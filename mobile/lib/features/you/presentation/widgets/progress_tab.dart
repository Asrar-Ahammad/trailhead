import '../../domain/you_use_case_progress_calendar.dart';
import '../../state_management/you_bloc_activity_period.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'you_widget_progress_calendar.dart';
import 'package:trailhead_mobile/features/you/presentation/weekly_reports_list_screen.dart';
import 'package:trailhead_mobile/features/predictions/presentation/predictions_screen_race_predictions.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';

class ProgressTab extends StatelessWidget {
  const ProgressTab({super.key, required this.runs});

  final List<RunIsar> runs;

  @override
  Widget build(BuildContext context) {
    final retroColors = Theme.of(context).extension<AppColors>()!;
    final topInset =
        MediaQuery.paddingOf(context).top + kToolbarHeight + kTextTabBarHeight;

    return SingleChildScrollView(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.paddingOf(context).bottom + 24,
        top: topInset - 70,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── 12-Week Chart ──────────────────────────────────────────────
          Text(
            '12-WEEK PROGRESS',
            style: AppTextStyles.labelCaps(color: retroColors.accent),
          ),
          const SizedBox(height: 16),
          _buildLiveChart(context, retroColors),

          const SizedBox(height: 32),

          YouProgressCalendar(runs: runs),

          const SizedBox(height: 32),

          // ── Reports ────────────────────────────────────────────────────
          Text(
            'REPORTS',
            style: AppTextStyles.labelCaps(color: retroColors.accent),
          ),
          const SizedBox(height: 16),
          _buildNavCard(
            retroColors: retroColors,
            icon: PhosphorIcons.chartBarFill,
            title: 'Weekly Reports',
            subtitle: 'Historical week-by-week summaries',
            onTap: () {
              context.read<AudioCubit>().playWeeklyReportsTap();
              context.read<HapticsCubit>().lightImpact();
              AppNavigator.push(
                context,
                AppNavigator.materialPageRoute(
                  builder: (_) => const WeeklyReportsListScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 32),

          // ── Tools ──────────────────────────────────────────────────────
          Text(
            'TOOLS',
            style: AppTextStyles.labelCaps(color: retroColors.accent),
          ),
          const SizedBox(height: 16),
          _buildNavCard(
            retroColors: retroColors,
            icon: PhosphorIcons.timerFill,
            title: 'Race Predictor',
            subtitle: 'AI-powered finishing times',
            onTap: () {
              context.read<AudioCubit>().playRacePredictorTap();
              context.read<HapticsCubit>().lightImpact();
              AppNavigator.push(
                context,
                AppNavigator.materialPageRoute(
                  builder: (_) => const PredictionScreen(),
                ),
              );
            },
          ),

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  // ── Reusable nav card ────────────────────────────────────────────────────
  Widget _buildNavCard({
    required AppColors retroColors,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: retroColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: retroColors.border.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, color: retroColors.accent, size: 32),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: AppTextStyles.bodyLargeBold(
                          color: retroColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: AppTextStyles.bodyMedium(
                          color: retroColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  PhosphorIcons.caretRight,
                  color: retroColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLiveChart(BuildContext context, AppColors colors) {
    final now = DateTime.now();
    final start = startOfProgressWindow(now);
    return BlocProvider(
      key: ValueKey(start),
      create: (_) => context.read<CreatePeriodActivitiesBloc>()(
        start,
        endOfProgressWindow(start),
      ),
      child: Builder(
        builder: (context) {
          final chartRuns =
              context.watch<PeriodActivitiesBloc>().state.valueOrNull ?? runs;
          final useMiles = context.watch<DistanceUnitCubit>().state;
          return RepaintBoundary(
            child: _build12WeekChart(colors, useMiles, chartRuns, now),
          );
        },
      ),
    );
  }

  Widget _build12WeekChart(
    AppColors retroColors,
    bool useMiles,
    List<RunIsar> runs,
    DateTime now,
  ) {
    final chartData = weeklyProgress(
      runs.map((run) => (date: run.startTime, distanceM: run.distanceM ?? 0)),
      now,
    );

    double maxY = 10;
    for (final val in chartData) {
      if (val > maxY) maxY = val + 5;
    }

    return Container(
      height: 250,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: retroColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: retroColors.border.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: BarChart(
        BarChartData(
          alignment: BarChartAlignment.spaceAround,
          maxY: maxY,
          barTouchData: BarTouchData(enabled: false),
          titlesData: FlTitlesData(
            show: true,
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: 3,
                maxIncluded: false,
                getTitlesWidget: (value, meta) {
                  if (value % 3 != 0) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Text(
                      'W${12 - value.toInt()}',
                      style: AppTextStyles.label(
                        color: retroColors.textSecondary,
                      ),
                    ),
                  );
                },
              ),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 64,
                getTitlesWidget: (value, meta) {
                  if (value == meta.max || value == meta.min || value == 0) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: Text(
                      '${RunFormatUtils.formatDistance(value * 1000, useMiles)} ${RunFormatUtils.getUnitString(useMiles)}',
                      style: AppTextStyles.label(
                        color: retroColors.textSecondary,
                      ).copyWith(fontSize: 10),
                      textAlign: TextAlign.right,
                      maxLines: 1,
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
            getDrawingHorizontalLine: (value) => FlLine(
              color: retroColors.border,
              strokeWidth: 1,
              dashArray: [4, 4],
            ),
          ),
          borderData: FlBorderData(show: false),
          barGroups: List.generate(12, (index) {
            return BarChartGroupData(
              x: index,
              barRods: [
                BarChartRodData(
                  toY: chartData[index],
                  color: retroColors.accent,
                  width: 12,
                  borderRadius: BorderRadius.circular(100),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}
