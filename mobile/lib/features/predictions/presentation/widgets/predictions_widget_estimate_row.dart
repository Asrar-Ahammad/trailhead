import 'package:flutter/material.dart';
import 'package:trailhead_mobile/features/predictions/domain/predictions_entity_race_predictions.dart';
import 'package:trailhead_mobile/features/predictions/domain/predictions_use_case_format_estimate.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_spacing.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';

/// Selectable race prediction row showing distance, target pace, and projected finish time.
class PredictionsEstimateRow extends StatelessWidget {
  const PredictionsEstimateRow({
    super.key,
    required this.estimate,
    required this.isSelected,
    required this.useMiles,
    required this.onTap,
  });

  final RaceEstimate estimate;
  final bool isSelected;
  final bool useMiles;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final formattedTime = formatRaceEstimate(estimate);
    final formattedPace = formatRacePace(estimate, useMiles: useMiles);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        button: true,
        selected: isSelected,
        label: '${estimate.label}, predicted $formattedTime at $formattedPace',
        child: PressableScale(
          onTap: onTap,
          child: AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 12,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? colors.accent.withValues(alpha: 0.08)
                  : colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isSelected ? colors.accent : colors.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  width: 4,
                  height: isSelected ? 28 : 16,
                  decoration: BoxDecoration(
                    color: isSelected ? colors.accent : colors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        estimate.label,
                        style: AppTextStyles.bodyLargeBold(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formattedPace,
                        style: AppTextStyles.label(
                          color: colors.textSecondary,
                        ).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  formattedTime,
                  style: AppTextStyles.displayMedium(
                    color: isSelected ? colors.accent : colors.textPrimary,
                  ).copyWith(fontSize: 26),
                  textAlign: TextAlign.end,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
