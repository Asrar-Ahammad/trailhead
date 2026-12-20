import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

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

class _HomeTactilePressState extends State<HomeTactilePress>
    with SingleTickerProviderStateMixin {
  late final _scale = AnimationController.unbounded(vsync: this, value: 1);
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 610,
    ratio: .68,
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) _scale.value = 1;
  }

  void _release() {
    if (_reduceMotion) return;
    _scale.animateWith(
      SpringSimulation(
        _spring,
        _scale.value,
        1,
        _scale.velocity,
        snapToEnd: true,
      ),
    );
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) {
      if (_reduceMotion) return;
      _scale.animateTo(
        widget.pressedScale,
        duration: const Duration(milliseconds: 85),
        curve: Curves.easeOut,
      );
    },
    onTapUp: (_) => _release(),
    onTapCancel: _release,
    onTap: widget.onTap,
    child: ScaleTransition(scale: _scale, child: widget.child),
  );
}
