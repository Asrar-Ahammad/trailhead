import 'package:flutter/material.dart';
import '../../../goals/domain/goals_repository_targets.dart';
import '../../../goals/domain/goals_use_case_calculate_progress.dart';
import '../../../goals/state_management/goals_bloc_progress.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'home_widget_section_heading.dart';

import '../../../../shared/state_management/global/goals_cubit_targets.dart';
import '../../../goals/presentation/set_goals_sheet.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_text_styles.dart';

class GoalsProgressCard extends StatelessWidget {
  final AppColors retroColors;

  const GoalsProgressCard({super.key, required this.retroColors});

  @override
  Widget build(BuildContext context) {
    final goals =
        context.watch<GoalsCubit>().state.valueOrNull ?? const Goals.empty();
    final metrics = (
      daily: goals.dailyGoalMetric,
      monthly: goals.monthlyGoalMetric,
    );
    return BlocProvider(
      key: ValueKey(metrics),
      create: (_) => context.read<CreateGoalProgressBloc>()(metrics),
      child: _GoalsProgressContent(retroColors, goals),
    );
  }
}

class _GoalsProgressContent extends StatelessWidget {
  const _GoalsProgressContent(this.retroColors, this.goals);
  final AppColors retroColors;
  final Goals goals;

  String _formatNumber(double val, String metric) {
    if (metric == 'steps') {
      return val.toInt().toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (Match m) => '${m[1]},',
      );
    } else if (metric == 'distance') {
      return val.toStringAsFixed(1);
    } else {
      return val.toInt().toString();
    }
  }

  String _getMetricUnit(String metric) {
    switch (metric) {
      case 'steps':
        return 'steps';
      case 'distance':
        return 'km';
      case 'duration':
        return 'min';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress =
        context.watch<GoalProgressBloc>().state.valueOrNull ??
        (dailyProgress: 0.0, monthlyProgress: 0.0);
    final daily = GoalCompletion(progress.dailyProgress, goals.dailyGoalTarget);
    final monthly = GoalCompletion(
      progress.monthlyProgress,
      goals.monthlyGoalTarget,
    );
    final showMonthly =
        goals.monthlyGoalMetric != 'steps' && goals.monthlyGoalTarget > 0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          context.read<HapticsCubit>().lightImpact();
          SetGoalsSheet.show(context, retroColors);
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HomeSectionHeading(
              'GOALS',
              action: 'Edit goals',
              actionIcon: PhosphorIcons.notePencil,
            ),
            _goal(
              context,
              'Today',
              goals.dailyGoalMetric,
              progress.dailyProgress,
              goals.dailyGoalTarget,
              daily,
            ),
            const SizedBox(height: 6),
            Text(
              daily.isComplete
                  ? 'Goal completed! Keep it rolling.'
                  : '${daily.percent}% · ${_formatNumber(daily.remaining, goals.dailyGoalMetric)} ${_getMetricUnit(goals.dailyGoalMetric)} remaining today',
              style: AppTextStyles.label(
                color: daily.isComplete
                    ? retroColors.success
                    : retroColors.textSecondary,
              ),
            ),
            if (showMonthly)
              _goal(
                context,
                'This month',
                goals.monthlyGoalMetric,
                progress.monthlyProgress,
                goals.monthlyGoalTarget,
                monthly,
              ),
          ],
        ),
      ),
    );
  }

  Widget _goal(
    BuildContext context,
    String period,
    String metric,
    double value,
    double target,
    GoalCompletion completion,
  ) {
    final unit = _getMetricUnit(metric);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                period,
                style: AppTextStyles.bodyLargeBold(
                  color: retroColors.textPrimary,
                ),
              ),
              Text(
                '${_formatNumber(value, metric)} / ${_formatNumber(target, metric)} $unit',
                style: AppTextStyles.bodyMedium(
                  color: retroColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: completion.ratio),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
            builder: (context, ratio, _) => LinearProgressIndicator(
              semanticsLabel: '$period $unit',
              value: ratio,
              semanticsValue: '${completion.percent}%',
              minHeight: 7,
              borderRadius: BorderRadius.circular(8),
              backgroundColor: retroColors.border,
              color: completion.isComplete
                  ? retroColors.success
                  : retroColors.accent,
            ),
          ),
        ],
      ),
    );
  }
}
