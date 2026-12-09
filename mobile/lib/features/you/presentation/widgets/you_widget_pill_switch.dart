import 'package:flutter/material.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Option item for [YouPillSwitch].
class YouPillOption<T> {
  const YouPillOption({required this.value, required this.label});

  final T value;
  final String label;
}

/// Animated capsule segmented switch with a sliding pill thumb.
class YouPillSwitch<T> extends StatelessWidget {
  const YouPillSwitch({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    required this.colors,
    this.expand = false,
    this.backgroundColor,
    this.borderColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    this.fontSize = 10.5,
  });

  final T value;
  final List<YouPillOption<T>> options;
  final ValueChanged<T> onChanged;
  final AppColors colors;
  final bool expand;
  final Color? backgroundColor;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeTextColor = isDark ? colors.background : colors.textPrimary;
    final selectedIndex = options
        .indexWhere((o) => o.value == value)
        .clamp(0, options.length - 1);
    final alignmentX = options.length <= 1
        ? 0.0
        : -1.0 + (2.0 * selectedIndex) / (options.length - 1);
    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 240);

    final row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      children: [
        for (final option in options)
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (option.value != value) {
                  onChanged(option.value);
                }
              },
              child: Padding(
                padding: padding,
                child: AnimatedDefaultTextStyle(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  style: AppTextStyles.labelCaps(
                    color: option.value == value
                        ? activeTextColor
                        : colors.textSecondary,
                  ).copyWith(fontSize: fontSize),
                  child: Text(
                    option.label,
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    final stack = Stack(
      children: [
        Positioned.fill(
          child: AnimatedAlign(
            alignment: Alignment(alignmentX, 0),
            duration: duration,
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 1 / options.length,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
        row,
      ],
    );

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: backgroundColor ?? colors.surfaceRaised,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: borderColor ?? colors.border.withValues(alpha: 0.5),
        ),
      ),
      child: expand ? stack : IntrinsicWidth(child: stack),
    );
  }
}
