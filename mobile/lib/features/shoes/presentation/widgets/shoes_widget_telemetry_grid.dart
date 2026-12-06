import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/adaptive_columns.dart';

/// 2x2 telemetry grid for shoe performance metrics (runs, average pace,
/// longest run, and cumulative time logged).
class ShoeTelemetryGrid extends StatelessWidget {
  const ShoeTelemetryGrid({
    super.key,
    required this.colors,
    required this.totalRuns,
    required this.avgPaceLabel,
    required this.longestRunLabel,
    required this.totalTimeLabel,
  });

  final AppColors colors;
  final int totalRuns;
  final String avgPaceLabel;
  final String longestRunLabel;
  final String totalTimeLabel;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        icon: PhosphorIcons.personSimpleRun,
        label: 'TOTAL RUNS',
        value: '$totalRuns',
      ),
      (
        icon: PhosphorIcons.lightning,
        label: 'AVG PACE',
        value: avgPaceLabel,
      ),
      (
        icon: PhosphorIcons.trophy,
        label: 'LONGEST RUN',
        value: longestRunLabel,
      ),
      (
        icon: PhosphorIcons.timer,
        label: 'TIME LOGGED',
        value: totalTimeLabel,
      ),
    ];

    return AdaptiveColumns(
      maxColumns: 2,
      minColumnWidth: 145,
      spacing: 12,
      children: [
        for (final item in items)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Icon(item.icon, size: 14, color: colors.accent),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.label,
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
