import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/shoes/domain/shoes_repository_inventory.dart';
import 'package:trailhead_mobile/features/shoes/presentation/shoe_dashboard_screen.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';
import 'package:trailhead_mobile/shared/widgets/shoe_photo.dart';

/// Full-width gear summary card shown on [RunDetailScreen] for the shoe worn
/// during the activity, linking directly into [ShoeDashboardScreen].
class HistoryActivityShoeCard extends StatelessWidget {
  const HistoryActivityShoeCard({
    super.key,
    required this.shoe,
    required this.colors,
  });

  final ShoeGear shoe;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final unit = RunFormatUtils.getUnitString(useMiles);
    final totalDist = RunFormatUtils.distanceInUnit(shoe.distanceM, useMiles);
    final limit = useMiles ? shoe.limitKm * 0.621371 : shoe.limitKm;
    final safeLimit = limit > 0 ? limit : 600.0;
    final ratio = (totalDist / safeLimit).clamp(0.0, 1.0);
    final isOverLimit = totalDist > safeLimit;
    final barColor = !shoe.isActive
        ? colors.textSecondary
        : isOverLimit
        ? colors.error
        : ratio >= 0.85
        ? colors.warning
        : colors.accent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'GEAR WORN',
              style: AppTextStyles.labelCaps(color: colors.textSecondary),
            ),
            Text(
              '${totalDist.toStringAsFixed(1)} / ${safeLimit.round()} $unit',
              style: AppTextStyles.retroLabel(
                color: isOverLimit ? colors.error : colors.textSecondary,
              ).copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        PressableScale(
          onTap: () {
            context.read<HapticsCubit>().lightImpact();
            AppNavigator.push(
              context,
              AppNavigator.materialPageRoute(
                builder: (_) => ShoeDashboardScreen(shoe: shoe),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: colors.border.withValues(alpha: 0.6),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Hero(
                  tag: 'shoe_image_${shoe.clientShoeId ?? shoe.id}',
                  child: ShoePhoto(
                    source: shoe.imageUrl,
                    size: 64,
                    color: colors.accent,
                    background: Colors.transparent,
                    radius: 12,
                    iconSize: 32,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (shoe.brand != null &&
                          shoe.brand!.trim().isNotEmpty) ...[
                        Text(
                          shoe.brand!.trim().toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.labelCaps(
                            color: colors.accent,
                          ).copyWith(fontSize: 10),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        shoe.name ?? 'Unknown Shoe',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.title(color: colors.textPrimary),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 4,
                          backgroundColor: colors.surfaceRaised,
                          valueColor: AlwaysStoppedAnimation(barColor),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colors.surfaceRaised,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.border.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Icon(
                    PhosphorIcons.caretRight,
                    color: colors.textSecondary,
                    size: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
