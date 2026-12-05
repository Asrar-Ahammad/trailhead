import 'package:flutter/material.dart';

/// Tactile press-scale wrapper for interactive cards and tiles on the home dashboard.
class HomeTactilePress extends StatefulWidget {
  const HomeTactilePress({
    super.key,
    required this.onTap,
    required this.child,
    this.pressedScale = 0.97,
  });

  final VoidCallback onTap;
  final Widget child;
  final double pressedScale;

  @override
  State<HomeTactilePress> createState() => _HomeTactilePressState();
}

class _HomeTactilePressState extends State<HomeTactilePress> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
