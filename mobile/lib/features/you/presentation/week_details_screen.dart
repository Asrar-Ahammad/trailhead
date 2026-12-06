import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/stats/data/models/weekly_report_model.dart';
import 'package:trailhead_mobile/features/you/presentation/weekly_activities_screen.dart';
import 'package:trailhead_mobile/features/you/presentation/widgets/you_widget_week_charts.dart';
import 'package:trailhead_mobile/features/you/presentation/widgets/you_widget_week_hero.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/adaptive_columns.dart';
import 'package:trailhead_mobile/shared/widgets/frosted_floating_top_bar.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';

class WeekDetailsScreen extends StatelessWidget {
  const WeekDetailsScreen({super.key, required this.report});

  final WeeklyReportModel report;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: colors.background,
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              topPad + 72,
              16,
              bottomPad + 32,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                WeekHeroCard(report: report, colors: colors),
                const SizedBox(height: 16),
                _StaggeredBlock(
                  delayMs: 60,
                  reduceMotion: reduceMotion,
                  child: _buildActivitiesCard(context, colors),
                ),
                const SizedBox(height: 24),
                _StaggeredBlock(
                  delayMs: 110,
                  reduceMotion: reduceMotion,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'WEEKLY STATS',
                        style: AppTextStyles.labelCaps(color: colors.accent),
                      ),
                      const SizedBox(height: 12),
                      _buildStatsGrid(context, colors),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                _StaggeredBlock(
                  delayMs: 160,
                  reduceMotion: reduceMotion,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'DAILY AVERAGES',
                        style: AppTextStyles.labelCaps(color: colors.accent),
                      ),
                      const SizedBox(height: 12),
                      WeekDailyCharts(
                        dailyStats: report.dailyStats,
                        colors: colors,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: topPad + 8,
            left: 16,
            right: 16,
            child: FrostedFloatingTopBar(
              title: 'WEEK ${report.weekOfMonth}, ${report.startDate.year}',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivitiesCard(BuildContext context, AppColors colors) {
    final total = report.runCount + report.walkCount;
    return PressableScale(
      onTap: () {
        context.read<AudioCubit>().playActivitiesCardTap();
        context.read<HapticsCubit>().lightImpact();
        AppNavigator.push(
          context,
          AppNavigator.materialPageRoute(
            builder: (_) => WeeklyActivitiesScreen(report: report),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: colors.border.withValues(alpha: 0.6),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                PhosphorIcons.listBulletsFill,
                color: colors.accent,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Activities',
                    style: AppTextStyles.bodyLargeBold(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'View $total ${total == 1 ? 'workout' : 'workouts'} in this period',
                    style: AppTextStyles.bodyMedium(
                      color: colors.textSecondary,
                    ).copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                shape: BoxShape.circle,
                border: Border.all(color: colors.border.withValues(alpha: 0.5)),
              ),
              child: Icon(
                PhosphorIcons.caretRight,
                color: colors.textSecondary,
                size: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsGrid(BuildContext context, AppColors colors) {
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final unit = RunFormatUtils.getUnitString(useMiles);
    final workoutTime = RunFormatUtils.formatDuration(report.totalDurationS);
    final avgPace = RunFormatUtils.formatPace(
      report.totalDistanceM,
      report.totalDurationS,
      useMiles,
    );

    final items = [
      (
        icon: PhosphorIcons.fire,
        title: 'CALORIES',
        value: '${report.totalCalories.round()} kcal',
      ),
      (
        icon: PhosphorIcons.sneaker,
        title: 'STEPS',
        value: '${report.totalSteps}',
      ),
      (
        icon: PhosphorIcons.timer,
        title: 'DURATION',
        value: workoutTime,
      ),
      (
        icon: PhosphorIcons.lightning,
        title: 'AVG PACE',
        value: '$avgPace /$unit',
      ),
      (
        icon: PhosphorIcons.chartLine,
        title: 'AVG CADENCE',
        value: '${report.avgCadenceSpm.round()} spm',
      ),
      (
        icon: PhosphorIcons.ruler,
        title: 'AVG STRIDE',
        value: '${report.avgStrideLengthM.toStringAsFixed(2)} m',
      ),
    ];

    return AdaptiveColumns(
      maxColumns: 2,
      minColumnWidth: 126,
      spacing: 12,
      children: [
        for (final item in items)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(18),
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
                    Icon(item.icon, color: colors.accent, size: 15),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelCaps(
                          color: colors.textSecondary,
                        ).copyWith(fontSize: 10),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    item.value,
                    style: AppTextStyles.headline(
                      color: colors.textPrimary,
                    ).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _StaggeredBlock extends StatelessWidget {
  const _StaggeredBlock({
    required this.delayMs,
    required this.reduceMotion,
    required this.child,
  });

  final int delayMs;
  final bool reduceMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion) return child;
    final totalMs = 260 + delayMs;
    final start = delayMs / totalMs;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: totalMs),
      builder: (context, value, _) {
        final t = CurvedAnimation(
          parent: AlwaysStoppedAnimation(value),
          curve: Interval(start, 1.0, curve: Curves.easeOutCubic),
        ).value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * 14),
            child: child,
          ),
        );
      },
    );
  }
}
