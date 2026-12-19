import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';

/// Clickable summary card on [ShoeDashboardScreen] that opens all activities
/// logged with the selected shoe.
class ShoeRecentActivityCard extends StatelessWidget {
  const ShoeRecentActivityCard({
    super.key,
    required this.colors,
    required this.runs,
    required this.useMiles,
    required this.onTap,
  });

  final AppColors colors;
  final List<RunIsar> runs;
  final bool useMiles;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final runCountLabel = '${runs.length} ${runs.length == 1 ? 'RUN' : 'RUNS'}';
    final latestRun = runs.isNotEmpty ? runs.first : null;
    final unit = RunFormatUtils.getUnitString(useMiles);

    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.surfaceRaised,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border),
              ),
              child: Icon(
                PhosphorIcons.sneakerMove,
                size: 20,
                color: colors.accent,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'RECENT ACTIVITY',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelCaps(
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        runCountLabel,
                        style: AppTextStyles.retroLabel(
                          color: colors.accent,
                        ).copyWith(
                          fontSize: 11,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (latestRun == null)
                    Text(
                      'No runs tracked with this gear yet.',
                      style: AppTextStyles.bodyMedium(
                        color: colors.textSecondary,
                      ),
                    )
                  else
                    Text(
                      '${RunFormatUtils.getRunTitle(latestRun.title, latestRun.startTime, activityType: latestRun.activityType ?? 'run', distanceM: latestRun.distanceM, subjectiveEffort: latestRun.subjectiveEffort, conditions: latestRun.conditions)} • ${RunFormatUtils.formatDistance(latestRun.distanceM ?? 0, useMiles)} $unit',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyLargeBold(
                        color: colors.textPrimary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(
              PhosphorIcons.caretRight,
              size: 18,
              color: colors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
