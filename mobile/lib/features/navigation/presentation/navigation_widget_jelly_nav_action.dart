import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../shared/theme/app_colors.dart';

/// Floating action that stretches from the right edge of the navigation pill.
class JellyNavAction extends StatefulWidget {
  const JellyNavAction({
    super.key,
    required this.visible,
    required this.colors,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    required this.navBar,
    this.busy = false,
  });

  final bool visible;
  final AppColors colors;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Widget navBar;
  final bool busy;

  @override
  State<JellyNavAction> createState() => _JellyNavActionState();
}

class _JellyNavActionState extends State<JellyNavAction>
    with SingleTickerProviderStateMixin {
  static final _showSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 178.0,
    ratio: 0.48,
  );
  static final _hideSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 235.0,
    ratio: 0.55,
  );

  late final AnimationController _controller;
  bool _pressed = false;
  late IconData _icon;
  late String _tooltip;
  late bool _busy;

  void _rememberAction() {
    _icon = widget.icon;
    _tooltip = widget.tooltip;
    _busy = widget.busy;
  }

  @override
  void initState() {
    super.initState();
    _rememberAction();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: widget.visible ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant JellyNavAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the outgoing action intact until it disappears behind the pill.
    if (widget.visible) _rememberAction();
    if (!widget.visible || widget.busy) _pressed = false;
    if (oldWidget.visible == widget.visible) return;
    final target = widget.visible ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = target;
      return;
    }
    _controller.animateWith(
      SpringSimulation(
        widget.visible ? _showSpring : _hideSpring,
        _controller.value,
        target,
        _controller.velocity,
        snapToEnd: true,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = widget.visible ? 1 : 0;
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
    final fabButton = Tooltip(
      message: _tooltip,
      child: GestureDetector(
        onTapDown: _busy ? null : (_) => setState(() => _pressed = true),
        onTapUp: _busy ? null : (_) => setState(() => _pressed = false),
        onTapCancel: _busy ? null : () => setState(() => _pressed = false),
        onTap: _busy ? null : widget.onTap,
        child: AnimatedScale(
          scale: (_pressed && !reduceMotion) ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: widget.colors.accent,
              shape: BoxShape.circle,
            ),
            child: _busy
                ? Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: widget.colors.background,
                        strokeWidth: 2.5,
                      ),
                    ),
                  )
                : Icon(_icon, color: widget.colors.background, size: 24),
          ),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: _controller,
      child: fabButton,
      builder: (context, button) {
        // Changing the trailing space already moves the pill. Measure the
        // liquid neck from that moving edge, in the button's paint space.
        final travel = _controller.value.clamp(-0.18, 1.2);
        final t = travel.clamp(0.0, 1.0);
        final stretch = math.sin(math.pi * t);
        final rebound = math.max(0.0, travel - 1);
        final impact = math.max(0.0, -travel);
        final space = 72.0 * math.max(0.0, travel) + 16 * stretch;
        final shift = 10 * stretch;
        final scaleX = 0.56 + 0.44 * t + 0.21 * stretch - 0.8 * rebound;
        final scaleY = 0.56 + 0.44 * t - 0.16 * stretch + 0.68 * rebound;
        final pillY = 1 + 0.055 * stretch - 0.58 * impact;

        return Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerRight,
          children: [
            if (t > 0)
              Positioned(
                right: 0,
                width: 60,
                height: 60,
                child: IgnorePointer(
                  ignoring: !widget.visible,
                  child: ExcludeSemantics(
                    excluding: !widget.visible,
                    child: Opacity(
                      opacity: const Interval(
                        0.06,
                        0.38,
                        curve: Curves.easeOut,
                      ).transform(t),
                      child: CustomPaint(
                        painter: t > 0.24 && t < 0.96
                            ? _JellyNeck(
                                progress: t,
                                pillEdge: 60 - space,
                                pillRadius: 30 * pillY,
                                center: 30 + shift,
                                rx: 30 * scaleX,
                                ry: 30 * scaleY,
                                color: widget.colors.accent,
                              )
                            : null,
                        child: Transform.translate(
                          offset: Offset(shift, 0),
                          child: Transform.scale(
                            scaleX: scaleX,
                            scaleY: scaleY,
                            child: button,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              key: const ValueKey('navigation-pill'),
              padding: EdgeInsets.only(right: space),
              child: Transform.scale(
                alignment: Alignment.centerRight,
                scaleX: 1 + 0.12 * impact,
                scaleY: pillY,
                child: widget.navBar,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Two mirrored curves stretch between the pill and the button. Their waist
/// pinches closed first, leaving a short rounded lip on each side of the snap.
class _JellyNeck extends CustomPainter {
  const _JellyNeck({
    required this.progress,
    required this.pillEdge,
    required this.pillRadius,
    required this.center,
    required this.rx,
    required this.ry,
    required this.color,
  });

  final double progress, pillEdge, pillRadius, center, rx, ry;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final left = center - rx;
    final gap = left - pillEdge;
    if (gap <= -14) return;
    final pinch = const Interval(
      0.58,
      0.91,
      curve: Curves.easeInOut,
    ).transform(progress);
    final release = const Interval(
      0.91,
      0.96,
      curve: Curves.easeOut,
    ).transform(progress);
    final contact = ((gap + 14) / 10).clamp(0.0, 1.0);
    final h =
        math.min(ry * 0.92, 23.0) *
        contact *
        (1 - 0.34 * pinch) *
        (1 - release);
    final waist = h * 0.69 * (1 - pinch);
    final mid = (left + pillEdge) / 2;
    canvas.translate(0, size.height / 2);

    void lip(double edge, double radiusX, double radiusY, double direction) {
      // Begin just inside each ellipse to avoid a hairline at the join.
      final inset = radiusX * (1 - math.sqrt(1 - h * h / (radiusY * radiusY)));
      final root = edge - direction * (inset + 1);
      final tip = mid + (edge - mid) * release;
      final span = tip - root;
      if (span * direction <= 0) return;
      final path = Path()
        ..moveTo(root, -h)
        ..cubicTo(
          root + span * 0.28,
          -waist,
          tip - span * 0.48,
          -waist,
          tip,
          -waist,
        )
        ..lineTo(tip, waist)
        ..cubicTo(tip - span * 0.48, waist, root + span * 0.28, waist, root, h)
        ..close();
      canvas.drawPath(path, Paint()..color = color);
    }

    lip(pillEdge, 30, pillRadius, 1);
    lip(left, rx, ry, -1);
  }

  @override
  bool shouldRepaint(_JellyNeck old) =>
      old.progress != progress || old.color != color;
}
