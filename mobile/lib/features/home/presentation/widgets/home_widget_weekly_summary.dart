import 'package:trailhead_mobile/features/home/domain/home_use_case_weekly_summary.dart';
import 'package:flutter/material.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'home_widget_distance_chart.dart';

class HomeWeeklySummary extends StatelessWidget {
  final WeeklySummary summary;
  final AppColors colors;
  final bool useMiles;
  final String? trend;

  const HomeWeeklySummary({
    super.key,
    this.trend,
    required this.summary,
    required this.colors,
    required this.useMiles,
  });

  @override
  Widget build(BuildContext context) {
    final displayDistance = summary.distanceForUnit(useMiles);
    final unitStr = useMiles ? 'MI' : 'KM';
    final avgPerRun = summary.averageDistance(useMiles);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'THIS WEEK',
          style: AppTextStyles.labelCaps(color: colors.textSecondary),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              TweenAnimationBuilder<double>(
                key: ValueKey((
                  useMiles,
                  MediaQuery.disableAnimationsOf(context),
                )),
                tween: Tween(end: displayDistance),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => Text(
                  value.toStringAsFixed(1),
                  semanticsLabel: displayDistance.toStringAsFixed(1),
                  style: AppTextStyles.displayHero(color: colors.textPrimary)
                      .copyWith(
                        fontSize: 96,
                        fontStyle: FontStyle.italic,
                        height: 1,
                        letterSpacing: -2,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                unitStr,
                style: AppTextStyles.displayMedium(
                  color: colors.accent,
                ).copyWith(fontSize: 28, fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
        if (trend?.isNotEmpty ?? false) ...[
          const SizedBox(height: 6),
          Text(
            trend!,
            style: AppTextStyles.bodyMedium(color: colors.textSecondary),
          ),
        ],
        const SizedBox(height: 12),
        HomeDistanceChart(
          chartData: summary.chartData,
          colors: colors,
          useMiles: useMiles,
          leading: _StreakBadge(
            streakDays: summary.streakDays,
            atRisk: summary.streakAtRisk,
            colors: colors,
          ),
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _metric('ACTIVITIES', summary.runCount.toString()),
            _metric('AVG / RUN', '${avgPerRun.toStringAsFixed(1)} $unitStr'),
            _metric('ACTIVE DAYS', '${summary.activeDays} / 7'),
          ],
        ),
        if (summary.streakAtRisk) ...[
          const SizedBox(height: 12),
          _StreakWarningBanner(colors: colors),
        ],
      ],
    );
  }

  Widget _metric(String label, String value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppTextStyles.displayMedium(
                color: colors.textPrimary,
              ).copyWith(fontSize: 30, height: 1.1),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.labelCaps(
              color: colors.textSecondary,
            ).copyWith(fontSize: 10),
          ),
        ],
      ),
    ),
  );
}

class _StreakBadge extends StatelessWidget {
  const _StreakBadge({
    required this.streakDays,
    required this.atRisk,
    required this.colors,
  });

  final int streakDays;
  final bool atRisk;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final active = streakDays > 0;
    final tint = atRisk
        ? colors.warning
        : active
        ? colors.accent
        : colors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: active ? tint.withValues(alpha: 0.14) : colors.surfaceRaised,
        borderRadius: BorderRadius.circular(12),
        border: atRisk
            ? Border.all(color: colors.warning.withValues(alpha: 0.4))
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            active ? PhosphorIcons.flameFill : PhosphorIcons.flame,
            color: tint,
            size: 13,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              '$streakDays DAY STREAK',
              style: AppTextStyles.labelCaps(
                color: tint,
              ).copyWith(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakWarningBanner extends StatelessWidget {
  const _StreakWarningBanner({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.warning.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(PhosphorIcons.warningCircle, color: colors.warning, size: 14),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'No rest days left — log an activity today or streak resets tomorrow.',
              style: AppTextStyles.bodyMedium(
                color: colors.warning,
              ).copyWith(fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }
}
