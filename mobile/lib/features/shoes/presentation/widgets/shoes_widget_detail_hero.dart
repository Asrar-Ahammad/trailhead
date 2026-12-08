import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/shoes/domain/shoes_repository_inventory.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';
import 'package:trailhead_mobile/shared/widgets/shoe_photo.dart';

/// Spotlight hero header for [ShoeDashboardScreen], preserving the [Hero]
/// transition from [ShoeInventoryCard] and providing tactile photo/edit actions.
class ShoeDetailHero extends StatelessWidget {
  const ShoeDetailHero({
    super.key,
    required this.shoe,
    required this.colors,
    required this.processing,
    required this.onPickPhoto,
  });

  final ShoeGear shoe;
  final AppColors colors;
  final bool processing;
  final VoidCallback onPickPhoto;

  @override
  Widget build(BuildContext context) {
    final statusColor = shoe.isActive ? colors.success : colors.textSecondary;
    final statusLabel = shoe.isActive ? 'ACTIVE ROTATION' : 'RETIRED';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  statusLabel,
                  style: AppTextStyles.retroLabel(
                    color: statusColor,
                  ).copyWith(fontSize: 11),
                ),
              ),
              PressableScale(
                onTap: processing ? null : onPickPhoto,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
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
                        PhosphorIcons.camera,
                        size: 14,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        shoe.imageUrl == null ? 'ADD PHOTO' : 'UPDATE',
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
          const SizedBox(height: 18),
          Center(
            child: Stack(
              alignment: Alignment.center,
              children: [
                Hero(
                  tag: 'shoe_image_${shoe.clientShoeId ?? shoe.id}',
                  child: ShoePhoto(
                    source: shoe.imageUrl,
                    size: 210,
                    color: colors.accent,
                    background: Colors.transparent,
                    radius: 20,
                    iconSize: 80,
                  ),
                ),
                if (processing)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: colors.background.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: colors.accent,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Removing background...',
                            style: AppTextStyles.label(
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (shoe.brand != null && shoe.brand!.trim().isNotEmpty) ...[
            Text(
              shoe.brand!.trim().toUpperCase(),
              textAlign: TextAlign.center,
              style: AppTextStyles.labelCaps(color: colors.accent),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            shoe.name ?? 'Unknown Shoe',
            textAlign: TextAlign.center,
            style: AppTextStyles.displayMedium(
              color: colors.textPrimary,
            ).copyWith(letterSpacing: -0.5, height: 1.05),
          ),
        ],
      ),
    );
  }
}
