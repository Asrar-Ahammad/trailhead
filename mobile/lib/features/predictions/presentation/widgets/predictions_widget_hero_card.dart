import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/predictions/domain/predictions_entity_race_predictions.dart';
import 'package:trailhead_mobile/features/predictions/domain/predictions_use_case_format_estimate.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_spacing.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Focused race prediction card showing projected finish time, pace, and distance.
class PredictionsHeroCard extends StatelessWidget {
  const PredictionsHeroCard({
    super.key,
    required this.estimate,
    required this.useMiles,
  });

  final RaceEstimate estimate;
  final bool useMiles;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: colors.accent.withValues(alpha: 0.4),
          width: 1.5,
        ),
      ),
      child: AnimatedSwitcher(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          if (reduceMotion) return child;
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.04),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: slide, child: child),
          );
        },
        child: Column(
          key: ValueKey(estimate.label),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        PhosphorIcons.flagCheckered,
                        size: 13,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'PREDICTED · ${estimate.label.toUpperCase()}',
                        style: AppTextStyles.labelCaps(
                          color: colors.accent,
                        ).copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Text(
                  estimate.distanceMeters <= 400
                      ? 'SPRINT ESTIMATE'
                      : 'RIEGEL PROJECTION',
                  style: AppTextStyles.label(
                    color: colors.textSecondary,
                  ).copyWith(fontSize: 11),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              formatRaceEstimate(estimate),
              style: AppTextStyles.displayLarge(
                color: colors.textPrimary,
              ).copyWith(
                fontSize: 60,
                height: 0.98,
                letterSpacing: -1.0,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Divider(height: 1, thickness: 1, color: colors.border),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _HeroMetric(
                    label: 'PROJECTED PACE',
                    value: formatRacePace(estimate, useMiles: useMiles),
                    colors: colors,
                  ),
                ),
                Container(
                  width: 1,
                  height: 32,
                  color: colors.border,
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.md),
                    child: _HeroMetric(
                      label: 'DISTANCE',
                      value: formatRaceDistance(estimate, useMiles: useMiles),
                      colors: colors,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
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
          style: AppTextStyles.label(
            color: colors.textSecondary,
          ).copyWith(fontSize: 11),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTextStyles.bodyLargeBold(
            color: colors.textPrimary,
          ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
        ),
      ],
    );
  }
}
