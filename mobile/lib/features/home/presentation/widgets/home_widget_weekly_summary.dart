import 'dart:ui';
import 'package:trailhead_mobile/features/home/domain/home_use_case_weekly_summary.dart';
import 'package:flutter/material.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:google_fonts/google_fonts.dart';

class HomeWeeklySummary extends StatelessWidget {
  final WeeklySummary summary;
  final AppColors colors;
  final bool useMiles;

  const HomeWeeklySummary({
    required this.summary,
    required this.colors,
    required this.useMiles,
  });

  @override
  Widget build(BuildContext context) {
    final displayDistance = summary.distanceForUnit(useMiles);
    final unitStr = useMiles ? 'MI' : 'KM';
    final activeDaysCount = summary.activeDays;
    final avgPerRun = summary.averageDistance(useMiles);
    final todayWeekday = DateTime.now().weekday - 1; // 0 = Mon, 6 = Sun
    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: colors.border.withValues(alpha: 0.6),
          width: 1,
        ),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Row: Badge + Streak
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: colors.accent.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  'TRAIL // WEEKLY VOLUME',
                  style: GoogleFonts.pixelifySans(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                    color: colors.accent,
                  ),
                ),
              ),
              _StreakBadge(
                streakDays: summary.streakDays,
                atRisk: summary.streakAtRisk,
                colors: colors,
              ),
            ],
          ),
          if (summary.streakAtRisk) ...[
            const SizedBox(height: 10),
            _StreakWarningBanner(colors: colors),
          ],
          const SizedBox(height: 18),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Big distance hero
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      alignment: Alignment.centerLeft,
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            displayDistance.toStringAsFixed(1),
                            style: GoogleFonts.barlowCondensed(
                              fontSize: 48,
                              fontWeight: FontWeight.bold,
                              color: colors.textPrimary,
                              letterSpacing: 0.5,
                              height: 1.0,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            unitStr,
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: colors.accent,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      summary.runCount == 0
                          ? 'No runs logged yet this week'
                          : '${summary.runCount} ${summary.runCount == 1 ? 'activity' : 'activities'} logged',
                      style: AppTextStyles.bodyMedium(
                        color: colors.textSecondary,
                      ).copyWith(fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // 7-day mini weekday dots/bars
              Flexible(
                flex: 5,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 124),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceRaised,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: List.generate(weekdays.length, (i) {
                      final hasRun = summary.chartData[i] > 0;
                      final isToday = i == todayWeekday;
                      return Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 6,
                              height: 25,
                              decoration: BoxDecoration(
                                color: hasRun
                                    ? colors.accent
                                    : colors.textSecondary.withValues(
                                        alpha: 0.18,
                                      ),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                            const SizedBox(height: 6),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                weekdays[i],
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 11,
                                  fontWeight: isToday
                                      ? FontWeight.bold
                                      : FontWeight.w500,
                                  color: hasRun && isToday
                                      ? colors.accent
                                      : isToday
                                      ? colors.textPrimary
                                      : colors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Sub-metrics row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildSubMetric(
                    context,
                    icon: PhosphorIcons.sneakerMove,
                    label: 'ACTIVITIES',
                    value: summary.runCount.toString(),
                  ),
                ),
                Expanded(
                  child: _buildSubMetric(
                    context,
                    icon: PhosphorIcons.chartLineUp,
                    label: 'AVG / RUN',
                    value: '${avgPerRun.toStringAsFixed(1)} $unitStr',
                  ),
                ),
                Expanded(
                  child: _buildSubMetric(
                    context,
                    icon: PhosphorIcons.calendarDots,
                    label: 'ACTIVE DAYS',
                    value: '$activeDaysCount / 7',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubMetric(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: colors.accent, size: 14),
        const SizedBox(height: 4),
        SizedBox(
          height: MediaQuery.textScalerOf(context).scale(9) * 1.45,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: AppTextStyles.labelCaps(
                color: colors.textSecondary,
              ).copyWith(fontSize: 9),
            ),
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: Text(
            value,
            style: GoogleFonts.barlowCondensed(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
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
              style: AppTextStyles.labelCaps(color: tint).copyWith(fontSize: 11),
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
