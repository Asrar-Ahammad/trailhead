import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';

/// Frosted-glass circular icon button for flyover overlay controls.
class FlyoverCircleButton extends StatefulWidget {
  const FlyoverCircleButton({
    super.key,
    required this.colors,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final AppColors colors;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<FlyoverCircleButton> createState() => _FlyoverCircleButtonState();
}

class _FlyoverCircleButtonState extends State<FlyoverCircleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Tooltip(
      message: widget.tooltip,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: (_pressed && !reduceMotion) ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: widget.colors.surface.withValues(alpha: 0.65),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.colors.border.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Icon(
                  widget.icon,
                  color: widget.colors.textPrimary,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
