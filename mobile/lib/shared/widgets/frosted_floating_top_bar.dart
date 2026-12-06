import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Floating frosted-glass top bar with a circular back button and a right-aligned title pill.
class FrostedFloatingTopBar extends StatelessWidget {
  const FrostedFloatingTopBar({
    super.key,
    required this.title,
    this.onBack,
  });

  final String title;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Semantics(
          button: true,
          label: 'Back',
          child: Tooltip(
            message: 'Back',
            child: ClipOval(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Material(
                  color: colors.surface.withValues(alpha: 0.65),
                  shape: CircleBorder(
                    side: BorderSide(
                      color: colors.border.withValues(alpha: 0.35),
                      width: 1,
                    ),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onBack ?? () => AppNavigator.pop(context),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(
                        PhosphorIcons.arrowLeft,
                        color: colors.textPrimary,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: colors.border.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Center(
                  widthFactor: 1.0,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelCaps(color: colors.textPrimary),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
