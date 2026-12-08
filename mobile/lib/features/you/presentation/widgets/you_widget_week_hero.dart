import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/stats/data/models/weekly_report_model.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Hero distance and workout-breakdown card at the top of [WeekDetailsScreen].
class WeekHeroCard extends StatelessWidget {
  const WeekHeroCard({
    super.key,
    required this.report,
    required this.colors,
  });

  final WeeklyReportModel report;
  final AppColors colors;

  String _formatDateRange(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    final start = loc.formatShortMonthDay(report.startDate).toUpperCase();
    final end = loc.formatShortMonthDay(report.endDate).toUpperCase();
    return start == end ? start : '$start – $end';
  }

  @override
  Widget build(BuildContext context) {
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final distance = RunFormatUtils.distanceInUnit(
      report.totalDistanceM,
      useMiles,
    );
    final unit = RunFormatUtils.getUnitStringUpper(useMiles);
    final totalWorkouts = report.runCount + report.walkCount;

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.6),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'TOTAL DISTANCE',
                style: AppTextStyles.labelCaps(color: colors.textSecondary),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: colors.surfaceRaised,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  _formatDateRange(context),
                  style: AppTextStyles.retroLabel(
                    color: colors.textSecondary,
                  ).copyWith(
                    fontSize: 11,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(
              begin: reduceMotion ? distance : 0.0,
              end: distance,
            ),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 580),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    value.toStringAsFixed(2),
                    style: AppTextStyles.displayLarge(
                      color: colors.textPrimary,
                    ).copyWith(
                      fontSize: 54,
                      height: 1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    unit,
                    style: AppTextStyles.labelCaps(color: colors.accent),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _countItem(
                  PhosphorIcons.personSimpleRun,
                  '${report.runCount} ${report.runCount == 1 ? 'Run' : 'Runs'}',
                ),
                Container(width: 1, height: 16, color: colors.border),
                _countItem(
                  PhosphorIcons.personSimpleWalk,
                  '${report.walkCount} ${report.walkCount == 1 ? 'Walk' : 'Walks'}',
                ),
                Container(width: 1, height: 16, color: colors.border),
                Text(
                  '$totalWorkouts TOTAL',
                  style: AppTextStyles.retroLabel(
                    color: colors.accent,
                  ).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _countItem(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: colors.accent, size: 15),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTextStyles.bodyMediumBold(color: colors.textPrimary),
        ),
      ],
    );
  }
}
