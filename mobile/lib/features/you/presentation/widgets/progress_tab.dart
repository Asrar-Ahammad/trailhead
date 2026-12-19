import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/goals/domain/goals_repository_targets.dart';
import 'package:trailhead_mobile/features/heatmap/presentation/widgets/heatmap_widget_preview_card.dart';
import 'package:trailhead_mobile/features/predictions/presentation/predictions_screen_race_predictions.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/you/presentation/weekly_reports_list_screen.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/goals_cubit_targets.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

import '../../domain/you_use_case_progress_analytics.dart';
import '../../domain/you_use_case_progress_calendar.dart';
import '../../state_management/you_bloc_activity_period.dart';
import 'you_widget_pill_switch.dart';
import 'you_widget_progress_calendar.dart';
import 'you_widget_progress_pace_chart.dart';
import 'you_widget_progress_volume_chart.dart';

enum _TrendView { volume, pace }

/// Clean, scannable training progress dashboard for the You > Progress tab.
class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key, required this.runs});

  final List<RunIsar> runs;

  @override
  State<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<ProgressTab> {
  ProgressRange _range = ProgressRange.twelveWeeks;
  _TrendView _trendView = _TrendView.volume;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final goals =
        context.watch<GoalsCubit>().state.valueOrNull ?? const Goals.empty();
    final now = DateTime.now();

    final summary = computeProgressSummary(widget.runs, _range, now);
    final pacePoints = computePaceTrend(widget.runs, _range, now);
    final monthlyGoal = computeMonthlyGoalProgress(
      widget.runs,
      goals,
      now,
      useMiles: useMiles,
    );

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
          _OverviewCard(
            colors: colors,
            summary: summary,
            monthlyGoal: monthlyGoal,
            range: _range,
            useMiles: useMiles,
            onRangeChanged: (next) {
              context.read<HapticsCubit>().lightImpact();
              setState(() => _range = next);
            },
          ),
          const SizedBox(height: 16),
          HeatmapPreviewCard(colors: colors),
          const SizedBox(height: 16),
          _TrendSwitchBar(
            colors: colors,
            selected: _trendView,
            onChanged: (next) {
              context.read<HapticsCubit>().lightImpact();
              setState(() => _trendView = next);
            },
          ),
          const SizedBox(height: 10),
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 220),
            child: _trendView == _TrendView.volume
                ? KeyedSubtree(
                    key: const ValueKey('volume'),
                    child: _buildLiveVolumeChart(context, useMiles, now),
                  )
                : KeyedSubtree(
                    key: const ValueKey('pace'),
                    child: YouProgressPaceChart(
                      points: pacePoints,
                      useMiles: useMiles,
                    ),
                  ),
          ),
          const SizedBox(height: 16),
          YouProgressCalendar(runs: widget.runs),
          const SizedBox(height: 16),
          _ToolsCard(colors: colors),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildLiveVolumeChart(
    BuildContext context,
    bool useMiles,
    DateTime now,
  ) {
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
              context.watch<PeriodActivitiesBloc>().state.valueOrNull ??
              widget.runs;
          final buckets = computeWeeklyBuckets(chartRuns, now);
          return RepaintBoundary(
            child: YouProgressVolumeChart(
              buckets: buckets,
              useMiles: useMiles,
            ),
          );
        },
      ),
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.colors,
    required this.summary,
    required this.monthlyGoal,
    required this.range,
    required this.useMiles,
    required this.onRangeChanged,
  });

  final AppColors colors;
  final ProgressSummary summary;
  final MonthlyGoalProgress monthlyGoal;
  final ProgressRange range;
  final bool useMiles;
  final ValueChanged<ProgressRange> onRangeChanged;

  @override
  Widget build(BuildContext context) {
    final unit = RunFormatUtils.getUnitString(useMiles);
    final distance = RunFormatUtils.formatDistance(
      summary.totalDistanceM,
      useMiles,
    );
    final avgPace = summary.avgPaceSPerKm != null
        ? '${RunFormatUtils.formatPaceSeconds(summary.avgPaceSPerKm!, useMiles: useMiles)} /$unit'
        : '--';
    final duration = _formatDuration(summary.totalDurationS);
    final totalActivities = summary.runCount + summary.walkCount;
    final delta = summary.distanceDeltaPct;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            runSpacing: 6,
            children: [
              Text(
                'OVERVIEW',
                style: AppTextStyles.labelCaps(color: colors.accent),
              ),
              _RangePills(
                colors: colors,
                selected: range,
                onChanged: onRangeChanged,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                distance,
                style: GoogleFonts.barlowCondensed(
                  fontSize: 44,
                  fontWeight: FontWeight.bold,
                  color: colors.textPrimary,
                  height: 1.0,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                unit.toUpperCase(),
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: colors.accent,
                ),
              ),
              if (delta != null) ...[
                const Spacer(),
                _DeltaBadge(deltaPct: delta, colors: colors),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _InlineStat(
                  label: 'ACTIVITIES',
                  value: '$totalActivities',
                  colors: colors,
                ),
              ),
              _StatDivider(colors: colors),
              Expanded(
                child: _InlineStat(
                  label: 'AVG PACE',
                  value: avgPace,
                  colors: colors,
                ),
              ),
              _StatDivider(colors: colors),
              Expanded(
                child: _InlineStat(
                  label: 'TIME',
                  value: duration,
                  colors: colors,
                ),
              ),
            ],
          ),
          if (monthlyGoal.target > 0) ...[
            const SizedBox(height: 16),
            Divider(color: colors.border.withValues(alpha: 0.4), height: 1),
            const SizedBox(height: 14),
            _MonthlyGoalStrip(
              colors: colors,
              progress: monthlyGoal,
              useMiles: useMiles,
            ),
          ],
        ],
      ),
    );
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final mins = (seconds % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${mins}m';
    return '${mins}m';
  }
}

class _RangePills extends StatelessWidget {
  const _RangePills({
    required this.colors,
    required this.selected,
    required this.onChanged,
  });

  final AppColors colors;
  final ProgressRange selected;
  final ValueChanged<ProgressRange> onChanged;

  @override
  Widget build(BuildContext context) {
    return YouPillSwitch<ProgressRange>(
      value: selected,
      colors: colors,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      fontSize: 10,
      options: const [
        YouPillOption(value: ProgressRange.fourWeeks, label: '4W'),
        YouPillOption(value: ProgressRange.twelveWeeks, label: '12W'),
        YouPillOption(value: ProgressRange.allTime, label: 'ALL'),
      ],
      onChanged: onChanged,
    );
  }
}

class _DeltaBadge extends StatelessWidget {
  const _DeltaBadge({required this.deltaPct, required this.colors});

  final double deltaPct;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final up = deltaPct >= 0;
    final tint = up ? colors.success : colors.error;
    final sign = up ? '+' : '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$sign${deltaPct.round()}% vs prior',
        style: AppTextStyles.label(color: tint).copyWith(
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _InlineStat extends StatelessWidget {
  const _InlineStat({
    required this.label,
    required this.value,
    required this.colors,
  });

  final String label;
  final String value;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.labelCaps(
            color: colors.textSecondary,
          ).copyWith(fontSize: 9.5),
        ),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: AppTextStyles.bodyLargeBold(color: colors.textPrimary),
          ),
        ),
      ],
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: colors.border.withValues(alpha: 0.5),
    );
  }
}

class _MonthlyGoalStrip extends StatelessWidget {
  const _MonthlyGoalStrip({
    required this.colors,
    required this.progress,
    required this.useMiles,
  });

  final AppColors colors;
  final MonthlyGoalProgress progress;
  final bool useMiles;

  @override
  Widget build(BuildContext context) {
    final unit = progress.metric == 'steps'
        ? 'steps'
        : progress.metric == 'duration'
        ? 'min'
        : RunFormatUtils.getUnitString(useMiles);
    final currentText = progress.metric == 'distance'
        ? progress.current.toStringAsFixed(1)
        : progress.current.round().toString();
    final targetText = progress.metric == 'distance'
        ? progress.target.toStringAsFixed(0)
        : progress.target.round().toString();
    final pct = (progress.progressFraction * 100).round().clamp(0, 100);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 6,
          children: [
            Text(
              'Monthly Goal',
              style: AppTextStyles.bodyMediumBold(color: colors.textPrimary),
            ),
            Text(
              '$currentText / $targetText $unit · $pct%',
              style: AppTextStyles.label(color: colors.textSecondary),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress.progressFraction.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: colors.surfaceRaised,
            valueColor: AlwaysStoppedAnimation<Color>(
              pct >= 100 ? colors.success : colors.accent,
            ),
          ),
        ),
      ],
    );
  }
}

class _TrendSwitchBar extends StatelessWidget {
  const _TrendSwitchBar({
    required this.colors,
    required this.selected,
    required this.onChanged,
  });

  final AppColors colors;
  final _TrendView selected;
  final ValueChanged<_TrendView> onChanged;

  @override
  Widget build(BuildContext context) {
    return YouPillSwitch<_TrendView>(
      value: selected,
      colors: colors,
      expand: true,
      backgroundColor: colors.surface,
      borderColor: colors.border.withValues(alpha: 0.6),
      padding: const EdgeInsets.symmetric(vertical: 9),
      fontSize: 12,
      options: const [
        YouPillOption(value: _TrendView.volume, label: 'Weekly Volume'),
        YouPillOption(value: _TrendView.pace, label: 'Pace Progression'),
      ],
      onChanged: onChanged,
    );
  }
}

class _ToolsCard extends StatelessWidget {
  const _ToolsCard({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Column(
          children: [
            _ToolRow(
              colors: colors,
              icon: PhosphorIcons.chartBarFill,
              title: 'Weekly Reports',
              subtitle: 'Week-by-week training summaries',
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
            Divider(
              color: colors.border.withValues(alpha: 0.4),
              height: 1,
              indent: 66,
              endIndent: 16,
            ),
            _ToolRow(
              colors: colors,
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
          ],
        ),
      ),
    );
  }
}

class _ToolRow extends StatelessWidget {
  const _ToolRow({
    required this.colors,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final AppColors colors;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: colors.accent, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.bodyLargeBold(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: AppTextStyles.bodyMedium(
                      color: colors.textSecondary,
                    ).copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
            Icon(
              PhosphorIcons.caretRight,
              color: colors.textSecondary,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }
}
