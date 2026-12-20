import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

class HomeFadeIn extends StatefulWidget {
  const HomeFadeIn({super.key, required this.child, this.delayMs = 0});

  final Widget child;
  final int delayMs;

  @override
  State<HomeFadeIn> createState() => _HomeFadeInState();
}

class _HomeFadeInState extends State<HomeFadeIn>
    with SingleTickerProviderStateMixin {
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 440,
    ratio: 1,
  );
  late final _controller = AnimationController(vsync: this);
  Timer? _delay;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _delay?.cancel();
      _controller.value = 1;
      _started = true;
    } else if (!_started) {
      _started = true;
      if (widget.delayMs == 0) {
        _enter();
      } else {
        _delay = Timer(Duration(milliseconds: widget.delayMs), _enter);
      }
    }
  }

  void _enter() {
    _controller.animateWith(
      SpringSimulation(_spring, 0, 1, 0, snapToEnd: true),
    );
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _controller,
    child: AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, (1 - _controller.value) * 8),
        child: child,
      ),
      child: widget.child,
    ),
  );
}
