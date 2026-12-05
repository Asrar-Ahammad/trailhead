import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// Critically damped spring-animated bottom padding wrapper for active run overlays.
class SpringBottomInset extends StatefulWidget {
  const SpringBottomInset({
    super.key,
    required this.bottomPadding,
    required this.child,
  });

  final double bottomPadding;
  final Widget child;

  @override
  State<SpringBottomInset> createState() => _SpringBottomInsetState();
}

class _SpringBottomInsetState extends State<SpringBottomInset>
    with SingleTickerProviderStateMixin {
  // Matches MainScaffold's critically damped spring (dampingRatio: 1.0, response: 0.35s).
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 322.0,
    ratio: 1.0,
  );

  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: widget.bottomPadding,
    );
  }

  @override
  void didUpdateWidget(covariant SpringBottomInset oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.bottomPadding - widget.bottomPadding).abs() > 0.5) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.animateTo(
          widget.bottomPadding,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      } else {
        _controller.animateWith(
          SpringSimulation(
            _spring,
            _controller.value,
            widget.bottomPadding,
            _controller.velocity,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final bottom = _controller.value < 0 ? 0.0 : _controller.value;
        return Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
