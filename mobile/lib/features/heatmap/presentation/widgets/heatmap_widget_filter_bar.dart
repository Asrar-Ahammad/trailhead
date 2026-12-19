import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import '../../domain/heatmap_entity_route.dart';
import '../../state_management/heatmap_bloc_map.dart';
import 'heatmap_palette.dart';

/// Floating glass filter and heat-legend bar for [HeatmapScreen].
class HeatmapFilterBar extends StatelessWidget {
  const HeatmapFilterBar({
    super.key,
    required this.colors,
    required this.filter,
  });

  final AppColors colors;
  final HeatmapFilter filter;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: isDark ? 0.72 : 0.84),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: colors.border.withValues(alpha: 0.6)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final range in HeatmapTimeRange.values) ...[
                            _FilterPill(
                              label: range.label,
                              selected: filter.range == range,
                              colors: colors,
                              onTap: () {
                                context.read<HapticsCubit>().lightImpact();
                                context.read<HeatmapBloc>().add(
                                  ChangeHeatmapRange(range),
                                );
                              },
                            ),
                            const SizedBox(width: 6),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 1,
                    height: 20,
                    color: colors.border.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 8),
                  for (final type in HeatmapActivityType.values) ...[
                    _FilterPill(
                      label: type.label,
                      selected: filter.activityType == type,
                      colors: colors,
                      onTap: () {
                        context.read<HapticsCubit>().lightImpact();
                        context.read<HeatmapBloc>().add(
                          ChangeHeatmapActivityType(type),
                        );
                      },
                    ),
                    if (type != HeatmapActivityType.values.last)
                      const SizedBox(width: 4),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact floating glass legend bar showing the LOW -> HOT color ramp.
class HeatmapLegendBar extends StatelessWidget {
  const HeatmapLegendBar({super.key, required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: isDark ? 0.72 : 0.84),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: colors.border.withValues(alpha: 0.6)),
          ),
          child: Row(
            children: [
              Text(
                'LESS',
                style: AppTextStyles.label(
                  color: colors.textSecondary,
                ).copyWith(fontSize: 9.5, letterSpacing: 0.8),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    gradient: const LinearGradient(
                      colors: HeatmapPalette.tiers,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'MORE',
                style: AppTextStyles.label(
                  color: colors.textSecondary,
                ).copyWith(fontSize: 9.5, letterSpacing: 0.8),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final AppColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? colors.accent.withValues(alpha: 0.18)
              : colors.surfaceRaised.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? colors.accent
                : colors.border.withValues(alpha: 0.5),
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.label(
            color: selected ? colors.accent : colors.textSecondary,
          ).copyWith(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
