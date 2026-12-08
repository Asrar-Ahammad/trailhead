import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/you/domain/you_use_case_progress_analytics.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Hero training summary card with period selector, total volume,
/// period-over-period delta, 4-stat grid, and streak/consistency strip.
class YouProgressHeroCard extends StatelessWidget {
  const YouProgressHeroCard({
    super.key,
    required this.summary,
    required this.range,
    required this.useMiles,
    required this.onRangeChanged,
  });

  final ProgressSummary summary;
  final ProgressRange range;
  final bool useMiles;
  final ValueChanged<ProgressRange> onRangeChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final unit = RunFormatUtils.getUnitStringUpper(useMiles);
    final distanceText = RunFormatUtils.formatDistance(
      summary.totalDistanceM,
      useMiles,
    );
    final paceText = summary.avgPaceSPerKm != null
        ? '${RunFormatUtils.formatPaceSeconds(summary.avgPaceSPerKm!, useMiles: useMiles)} /${RunFormatUtils.getUnitString(useMiles)}'
        : '--:--';
    final longestText = summary.longestDistanceM > 0
        ? '${RunFormatUtils.formatDistance(summary.longestDistanceM, useMiles)} ${RunFormatUtils.getUnitString(useMiles)}'
        : '--';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _RangeSelector(
            selected: range,
            colors: colors,
            reduceMotion: reduceMotion,
            onChanged: onRangeChanged,
          ),
          const SizedBox(height: 20),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      range.title,
                      style: AppTextStyles.labelCaps(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    AnimatedSwitcher(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      child: Align(
                        key: ValueKey('${range.name}-$distanceText-$unit'),
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text(
                                distanceText,
                                style: AppTextStyles.displayLarge(
                                  color: colors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                unit,
                                style: AppTextStyles.labelCaps(
                                  color: colors.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (summary.distanceDeltaPct case final delta?)
                _DeltaBadge(deltaPct: delta, colors: colors),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'ACTIVITIES',
                  value: '${summary.totalActivities}',
                  detail: '${summary.runCount} runs · ${summary.walkCount} walks',
                  colors: colors,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: 'ACTIVE TIME',
                  value: _formatDurationCompact(summary.totalDurationS),
                  detail: '${summary.activeDays} active days',
                  colors: colors,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _StatTile(
                  label: 'AVG PACE',
                  value: paceText,
                  detail: 'Weighted average',
                  colors: colors,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatTile(
                  label: 'ELEVATION',
                  value: '+${summary.totalElevationM.round()} m',
                  detail: 'Longest: $longestText',
                  colors: colors,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: colors.border.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(
                  PhosphorIcons.flameFill,
                  size: 16,
                  color: summary.weeklyStreak > 0
                      ? colors.accent
                      : colors.textSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  summary.weeklyStreak > 0
                      ? '${summary.weeklyStreak}-week active streak'
                      : 'Start a weekly streak this week',
                  style: AppTextStyles.bodyMediumBold(
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDurationCompact(int totalSeconds) {
    if (totalSeconds <= 0) return '0m';
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }
}

class _RangeSelector extends StatelessWidget {
  const _RangeSelector({
    required this.selected,
    required this.colors,
    required this.reduceMotion,
    required this.onChanged,
  });

  final ProgressRange selected;
  final AppColors colors;
  final bool reduceMotion;
  final ValueChanged<ProgressRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final selectedTextColor = isDark ? colors.background : colors.textPrimary;

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: ProgressRange.values.map((option) {
          final isSelected = option == selected;
          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: option.title,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    if (isSelected) return;
                    context.read<HapticsCubit>().lightImpact();
                    onChanged(option);
                  },
                  child: AnimatedContainer(
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    constraints: const BoxConstraints(minHeight: 40),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? colors.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      option.shortLabel,
                      style: AppTextStyles.label(
                        color: isSelected
                            ? selectedTextColor
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(growable: false),
      ),
    );
  }
}

class _DeltaBadge extends StatelessWidget {
  const _DeltaBadge({required this.deltaPct, required this.colors});

  final double deltaPct;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final rounded = deltaPct.round();
    final isPositive = rounded >= 0;
    final tint = isPositive ? colors.success : colors.error;
    final icon = isPositive ? PhosphorIcons.trendUp : PhosphorIcons.trendDown;
    final text = '${isPositive ? '+' : ''}$rounded% vs prior';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: tint.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: tint),
          const SizedBox(width: 5),
          Text(
            text,
            style: AppTextStyles.label(color: tint),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.detail,
    required this.colors,
  });

  final String label;
  final String value;
  final String detail;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.label(color: colors.textSecondary),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTextStyles.title(color: colors.textPrimary).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.bodyMedium(
              color: colors.textSecondary,
            ).copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}
