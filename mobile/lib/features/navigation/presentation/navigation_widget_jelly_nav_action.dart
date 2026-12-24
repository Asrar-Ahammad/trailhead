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
    this.buttonKey,
    this.jiggleToken = 0,
  });

  final bool visible;
  final AppColors colors;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Widget navBar;
  final bool busy;
  final GlobalKey? buttonKey;
  final int jiggleToken;

  @override
  State<JellyNavAction> createState() => _JellyNavActionState();
}

class _JellyNavActionState extends State<JellyNavAction>
    with TickerProviderStateMixin {
  static final _showSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 185.0,
    ratio: 0.56,
  );
  static final _hideSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 240.0,
    ratio: 0.62,
  );
  static final _jiggleSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 340.0,
    ratio: 0.44,
  );

  late final AnimationController _controller;
  late final AnimationController _jiggleController;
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
    _jiggleController = AnimationController.unbounded(
      vsync: this,
      value: 0.0,
    );
  }

  void _triggerJiggle() {
    if (!widget.visible || MediaQuery.disableAnimationsOf(context)) return;
    _jiggleController.animateWith(
      SpringSimulation(
        _jiggleSpring,
        0.0,
        0.0,
        6.2,
        snapToEnd: true,
      ),
    );
  }

  @override
  void didUpdateWidget(covariant JellyNavAction oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Keep the outgoing action intact until it disappears behind the pill.
    if (widget.visible) _rememberAction();
    if (!widget.visible || widget.busy) _pressed = false;
    if (oldWidget.jiggleToken != widget.jiggleToken) {
      _triggerJiggle();
    }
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
    _jiggleController.dispose();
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
        child: AnimatedBuilder(
          animation: _jiggleController,
          builder: (context, child) {
            final jiggle = _jiggleController.value.clamp(-0.4, 0.4);
            return Transform.scale(
              scaleX: 1.0 + jiggle * 0.24,
              scaleY: 1.0 - jiggle * 0.20,
              child: child,
            );
          },
          child: AnimatedScale(
            scale: (_pressed && !reduceMotion) ? 0.92 : 1.0,
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOut,
            child: Container(
              key: widget.buttonKey,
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
      ),
    );

    return AnimatedBuilder(
      animation: _controller,
      child: fabButton,
      builder: (context, button) {
        // Changing the trailing space already moves the pill. Measure the
        // metaball bridge from that moving edge, in the button's paint space.
        final travel = _controller.value.clamp(-0.12, 1.16);
        final t = travel.clamp(0.0, 1.0);
        final stretch = math.sin(math.pi * t);
        final rebound = math.max(0.0, travel - 1.0);
        final impact = math.max(0.0, -travel);
        final space = 72.0 * math.max(0.0, travel) + 8.0 * stretch;
        final shift = 4.5 * stretch;
        final scaleX = 0.62 + 0.38 * t + 0.11 * stretch - 0.35 * rebound;
        final scaleY = 0.62 + 0.38 * t - 0.08 * stretch + 0.30 * rebound;
        final pillY = 1.0 + 0.028 * stretch - 0.18 * impact;
        final pillX = 1.0 + 0.05 * impact;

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
                        0.04,
                        0.36,
                        curve: Curves.easeOut,
                      ).transform(t),
                      child: CustomPaint(
                        painter: _MetaballBridge(
                          progress: t,
                          pillEdge: 60.0 - space,
                          pillRadiusY: 30.0 * pillY,
                          fabCenterX: 30.0 + shift,
                          fabRadiusX: 30.0 * scaleX,
                          fabRadiusY: 30.0 * scaleY,
                          pillColor: widget.colors.surfaceRaised,
                          fabColor: widget.colors.accent,
                        ),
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
                scaleX: pillX,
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

double _smoothstep(double value) {
  final x = value.clamp(0.0, 1.0);
  return x * x * (3.0 - 2.0 * x);
}

/// Continuous metaball bridge spanning smoothly between the pill's right
/// semicircular cap and the FAB circle with a pill-to-accent gradient.
class _MetaballBridge extends CustomPainter {
  const _MetaballBridge({
    required this.progress,
    required this.pillEdge,
    required this.pillRadiusY,
    required this.fabCenterX,
    required this.fabRadiusX,
    required this.fabRadiusY,
    required this.pillColor,
    required this.fabColor,
  });

  final double progress;
  final double pillEdge;
  final double pillRadiusY;
  final double fabCenterX;
  final double fabRadiusX;
  final double fabRadiusY;
  final Color pillColor;
  final Color fabColor;

  @override
  void paint(Canvas canvas, Size size) {
    const pillRadiusX = 30.0;
    final pillCenterX = pillEdge - pillRadiusX;
    final fabLeft = fabCenterX - fabRadiusX;
    final gap = fabLeft - pillEdge;

    // Fade the bridge smoothly at both ends of travel and as separation grows,
    // avoiding any abrupt pop-in/out or sharp pinching horns.
    final openFade = _smoothstep(progress / 0.16);
    final closeFade = 1.0 - _smoothstep((progress - 0.80) / 0.20);
    final gapFade = 1.0 - _smoothstep(gap / 22.0);
    final strength = (openFade * closeFade * gapFade).clamp(0.0, 1.0);
    if (strength <= 0.004 || gap <= -pillRadiusX * 0.85) return;

    final alpha = _smoothstep(strength / 0.45);
    if (alpha <= 0.004) return;

    final angle = 0.42 + 0.42 * strength;
    final cosAngle = math.cos(angle);
    final sinAngle = math.sin(angle);

    // Anchor slightly inside each cap/circle so joins stay seamless.
    final pX = pillCenterX + pillRadiusX * cosAngle;
    final pY = pillRadiusY * sinAngle;
    final fX = fabCenterX - fabRadiusX * cosAngle;
    final fY = fabRadiusY * sinAngle;
    final span = fX - pX;
    if (span <= 1.0) return;

    final waistY = math.min(pY, fY) * (0.34 + 0.52 * strength);
    final midY = size.height * 0.5;
    final handle = span * 0.42;

    final path = Path()
      ..moveTo(pX, midY - pY)
      ..cubicTo(
        pX + handle,
        midY - waistY,
        fX - handle,
        midY - waistY,
        fX,
        midY - fY,
      )
      ..lineTo(fX, midY + fY)
      ..cubicTo(
        fX - handle,
        midY + waistY,
        pX + handle,
        midY + waistY,
        pX,
        midY + pY,
      )
      ..close();

    final maxY = math.max(pY, fY);
    final gradient = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        pillColor.withValues(alpha: alpha),
        Color.lerp(pillColor, fabColor, 0.55)!.withValues(alpha: alpha),
        fabColor.withValues(alpha: alpha),
      ],
      stops: const [0.0, 0.52, 1.0],
    );
    final paint = Paint()
      ..isAntiAlias = true
      ..shader = gradient.createShader(
        Rect.fromLTRB(pX, midY - maxY, fX, midY + maxY),
      );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _MetaballBridge oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.pillEdge != pillEdge ||
        oldDelegate.pillRadiusY != pillRadiusY ||
        oldDelegate.fabCenterX != fabCenterX ||
        oldDelegate.fabRadiusX != fabRadiusX ||
        oldDelegate.fabRadiusY != fabRadiusY ||
        oldDelegate.pillColor != pillColor ||
        oldDelegate.fabColor != fabColor;
  }
}
