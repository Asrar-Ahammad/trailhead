import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

class HomeFadeIn extends StatefulWidget {
  final Widget child;
  final int delayMs;

  const HomeFadeIn({super.key, required this.child, this.delayMs = 0});

  @override
  State<HomeFadeIn> createState() => _HomeFadeInState();
}

class _HomeFadeInState extends State<HomeFadeIn>
    with SingleTickerProviderStateMixin {
  // Critically damped Apple-style spring (dampingRatio: 1.0, response: 0.35s).
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 322.0,
    ratio: 1.0,
  );

  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(vsync: this, value: 0.0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1.0;
      return;
    }

    if (widget.delayMs > 0) {
      Future.delayed(Duration(milliseconds: widget.delayMs), () {
        if (mounted) {
          _controller.animateWith(SpringSimulation(_spring, 0.0, 1.0, 0.0));
        }
      });
    } else {
      _controller.animateWith(SpringSimulation(_spring, 0.0, 1.0, 0.0));
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) return widget.child;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * 12.0),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
