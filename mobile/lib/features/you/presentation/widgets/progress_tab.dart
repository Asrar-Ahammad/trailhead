import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/goals/domain/goals_repository_targets.dart';
import 'package:trailhead_mobile/features/predictions/presentation/predictions_screen_race_predictions.dart';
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
import 'you_widget_progress_calendar.dart';
import 'you_widget_progress_goal_card.dart';
import 'you_widget_progress_hero.dart';
import 'you_widget_progress_pace_chart.dart';
import 'you_widget_progress_volume_chart.dart';

/// Informative training progress dashboard for the You > Progress tab.
class ProgressTab extends StatefulWidget {
  const ProgressTab({super.key, required this.runs});

  final List<RunIsar> runs;

  @override
  State<ProgressTab> createState() => _ProgressTabState();
}

class _ProgressTabState extends State<ProgressTab> {
  ProgressRange _range = ProgressRange.twelveWeeks;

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
          YouProgressHeroCard(
            summary: summary,
            range: _range,
            useMiles: useMiles,
            onRangeChanged: (next) => setState(() => _range = next),
          ),
          const SizedBox(height: 16),
          YouProgressGoalCard(
            progress: monthlyGoal,
            useMiles: useMiles,
          ),
          const SizedBox(height: 16),
          _buildLiveVolumeChart(context, useMiles, now),
          const SizedBox(height: 16),
          YouProgressPaceChart(
            points: pacePoints,
            useMiles: useMiles,
          ),
          const SizedBox(height: 24),
          YouProgressCalendar(runs: widget.runs),
          const SizedBox(height: 28),
          Text(
            'REPORTS & TOOLS',
            style: AppTextStyles.labelCaps(color: colors.accent),
          ),
          const SizedBox(height: 12),
          _ProgressNavCard(
            colors: colors,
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
          const SizedBox(height: 12),
          _ProgressNavCard(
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
          const SizedBox(height: 16),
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

class _ProgressNavCard extends StatelessWidget {
  const _ProgressNavCard({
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
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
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
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: colors.accent, size: 24),
                ),
                const SizedBox(width: 14),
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
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTextStyles.bodyMedium(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  PhosphorIcons.caretRight,
                  color: colors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
