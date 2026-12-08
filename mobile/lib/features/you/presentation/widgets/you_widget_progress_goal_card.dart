import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/you/domain/you_use_case_progress_analytics.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Monthly goal progress card showing target completion, animated progress bar,
/// and remaining effort needed before the end of the month.
class YouProgressGoalCard extends StatelessWidget {
  const YouProgressGoalCard({
    super.key,
    required this.progress,
    required this.useMiles,
  });

  final MonthlyGoalProgress progress;
  final bool useMiles;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final pct = (progress.progressFraction * 100).round();
    final isComplete = progress.progressFraction >= 1.0;
    final barColor = isComplete ? colors.success : colors.accent;

    final currentLabel = _formatValue(progress.current, progress.metric);
    final targetLabel = _formatValue(progress.target, progress.metric);
    final remainingLabel = _formatValue(progress.remaining, progress.metric);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                isComplete
                    ? PhosphorIcons.checkCircleFill
                    : PhosphorIcons.target,
                size: 18,
                color: barColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'MONTHLY GOAL',
                  style: AppTextStyles.labelCaps(color: colors.accent),
                ),
              ),
              Text(
                '$pct%',
                style: AppTextStyles.bodyMediumBold(color: barColor).copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                currentLabel,
                style: AppTextStyles.displayMedium(color: colors.textPrimary),
              ),
              const SizedBox(width: 6),
              Text(
                '/ $targetLabel',
                style: AppTextStyles.bodyMedium(color: colors.textSecondary)
                    .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: progress.progressFraction),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 10,
                  color: barColor,
                  backgroundColor: colors.surfaceRaised,
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            isComplete
                ? 'Monthly target achieved! Keep building consistency.'
                : '$remainingLabel left · ${progress.daysLeftInMonth} days remaining this month',
            style: AppTextStyles.bodyMedium(color: colors.textSecondary),
          ),
        ],
      ),
    );
  }

  String _formatValue(double value, String metric) {
    switch (metric) {
      case 'runs':
        return '${value.round()} runs';
      case 'duration':
        return '${value.round()} min';
      case 'distance':
      default:
        return '${value.toStringAsFixed(1)} ${RunFormatUtils.getUnitString(useMiles)}';
    }
  }
}
