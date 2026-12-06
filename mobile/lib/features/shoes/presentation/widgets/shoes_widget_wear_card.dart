import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';

/// Displays total logged distance for a shoe alongside an animated wear-life
/// progress bar against the user-configurable lifespan limit.
class ShoeWearCard extends StatelessWidget {
  const ShoeWearCard({
    super.key,
    required this.colors,
    required this.displayDistance,
    required this.limitKm,
    required this.unitLabel,
    required this.useMiles,
    required this.isActive,
    required this.onEditLimit,
  });

  final AppColors colors;
  final double displayDistance;
  final double limitKm;
  final String unitLabel;
  final bool useMiles;
  final bool isActive;
  final VoidCallback onEditLimit;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final lifespanLimit = useMiles ? limitKm * 0.621371 : limitKm;
    final safeLimit = lifespanLimit > 0 ? lifespanLimit : 600.0;
    final ratio = (displayDistance / safeLimit).clamp(0.0, 1.0);
    final isOverLimit = displayDistance > safeLimit;
    final remaining = (safeLimit - displayDistance).clamp(0.0, safeLimit);
    final overLimit = isOverLimit ? displayDistance - safeLimit : 0.0;
    final percentUsed = ((displayDistance / safeLimit) * 100).round();

    final barColor = !isActive
        ? colors.textSecondary
        : isOverLimit
        ? colors.error
        : ratio >= 0.85
        ? colors.warning
        : colors.accent;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.border),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(
          begin: reduceMotion ? 1.0 : 0.0,
          end: 1.0,
        ),
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 620),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) {
          final animatedDist = displayDistance * t;
          final animatedRatio = ratio * t;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'TOTAL MILEAGE & WEAR',
                    style: AppTextStyles.labelCaps(color: colors.textSecondary),
                  ),
                  PressableScale(
                    onTap: onEditLimit,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceRaised,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: colors.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            PhosphorIcons.pencilSimple,
                            size: 12,
                            color: colors.accent,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'EDIT LIMIT',
                            style: AppTextStyles.labelCaps(
                              color: colors.textPrimary,
                            ).copyWith(fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    animatedDist.toStringAsFixed(1),
                    style: AppTextStyles.displayLarge(
                      color: colors.textPrimary,
                    ).copyWith(
                      fontSize: 48,
                      height: 1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    unitLabel.toUpperCase(),
                    style: AppTextStyles.labelCaps(color: colors.accent),
                  ),
                  const Spacer(),
                  Text(
                    '$percentUsed% USED',
                    style: AppTextStyles.retroLabel(
                      color: isOverLimit ? colors.error : colors.textSecondary,
                    ).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: animatedRatio,
                  minHeight: 8,
                  backgroundColor: colors.surfaceRaised,
                  valueColor: AlwaysStoppedAnimation(barColor),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isOverLimit
                        ? '${overLimit.toStringAsFixed(1)} $unitLabel over limit'
                        : '${remaining.toStringAsFixed(0)} $unitLabel remaining',
                    style: AppTextStyles.label(
                      color: isOverLimit ? colors.error : colors.textSecondary,
                    ),
                  ),
                  Text(
                    '${safeLimit.round()} $unitLabel limit',
                    style: AppTextStyles.label(color: colors.textSecondary),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
