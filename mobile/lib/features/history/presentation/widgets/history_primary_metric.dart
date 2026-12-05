import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_text_styles.dart';

class HistoryPrimaryMetric extends StatelessWidget {
  const HistoryPrimaryMetric({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.highlighted = false,
  });

  final String label;
  final String value;
  final String? unit;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          textAlign: TextAlign.center,
          style: AppTextStyles.labelCaps(
            color: colors.textSecondary,
          ).copyWith(fontSize: 10),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text.rich(
            TextSpan(
              text: value,
              children: [
                if (unit != null)
                  TextSpan(
                    text: ' $unit',
                    style: AppTextStyles.labelCaps(
                      color: colors.textSecondary,
                    ).copyWith(fontSize: 11, letterSpacing: 0),
                  ),
              ],
            ),
            maxLines: 1,
            softWrap: false,
            style: AppTextStyles.displayMedium(
              color: highlighted ? colors.accent : colors.textPrimary,
            ).copyWith(fontSize: 32, height: 1),
          ),
        ),
      ],
    );
  }
}
