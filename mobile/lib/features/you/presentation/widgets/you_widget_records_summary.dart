import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Hero summary card for You > Records showing benchmark count, gold count,
/// category coverage progress, and optional manual-PR add action.
class RecordsSummary extends StatelessWidget {
  const RecordsSummary({
    super.key,
    required this.count,
    required this.goldCount,
    required this.unlockedCategories,
    required this.totalCategories,
    required this.description,
    this.onAdd,
  });

  final int count;
  final int goldCount;
  final int unlockedCategories;
  final int totalCategories;
  final String description;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final buttonForeground = isDark ? colors.background : colors.textPrimary;
    final coverage = totalCategories > 0
        ? (unlockedCategories / totalCategories).clamp(0.0, 1.0)
        : 0.0;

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
          LayoutBuilder(
            builder: (context, constraints) {
              final stackAction =
                  constraints.maxWidth <
                  150 + MediaQuery.textScalerOf(context).scale(70);
              final action = onAdd == null
                  ? null
                  : FilledButton.icon(
                      onPressed: onAdd,
                      icon: const Icon(PhosphorIcons.plusBold, size: 14),
                      label: const Text('ADD PR'),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accent,
                        foregroundColor: buttonForeground,
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        textStyle: AppTextStyles.label(color: buttonForeground),
                      ),
                    );
              final header = Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      PhosphorIcons.trophyFill,
                      color: colors.accent,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$count BENCHMARKS · $goldCount GOLD #1',
                          style: AppTextStyles.labelCaps(
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          description,
                          style: AppTextStyles.bodyMedium(
                            color: colors.textSecondary,
                          ).copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  if (action != null && !stackAction) ...[
                    const SizedBox(width: 8),
                    action,
                  ],
                ],
              );
              if (!stackAction || action == null) return header;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [header, const SizedBox(height: 8), action],
              );
            },
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  'CATEGORY COVERAGE',
                  style: AppTextStyles.label(color: colors.textSecondary),
                ),
              ),
              Text(
                '$unlockedCategories / $totalCategories',
                style: AppTextStyles.bodyMediumBold(
                  color: colors.textPrimary,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: coverage),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 500),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  color: colors.accent,
                  backgroundColor: colors.surfaceRaised,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
