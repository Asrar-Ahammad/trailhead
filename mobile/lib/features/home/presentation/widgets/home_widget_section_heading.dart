import 'package:flutter/material.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_text_styles.dart';

class HomeSectionHeading extends StatelessWidget {
  const HomeSectionHeading(
    this.title, {
    super.key,
    required this.action,
    required this.actionIcon,
    this.icon,
  });

  final String title;
  final String action;
  final IconData actionIcon;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: colors.accent),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                title,
                style: AppTextStyles.title(
                  color: colors.textPrimary,
                ).copyWith(fontWeight: FontWeight.w800, fontSize: 20),
              ),
            ),
          ],
        ),
        Tooltip(
          message: action,
          child: Icon(actionIcon, color: colors.textPrimary, size: 22),
        ),
      ],
    );
  }
}
