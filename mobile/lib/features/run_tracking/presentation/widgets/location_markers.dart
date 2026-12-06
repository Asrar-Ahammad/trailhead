import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../domain/run_tracking_use_case_heading_fusion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// LOCATED MARKER  (static — no animation)
// A clean, minimal two-ring dot that sits on the user's position.
// White outer ring → subtle shadow → solid accent core.
// ─────────────────────────────────────────────────────────────────────────────

class LocatedMarker extends StatefulWidget {
  final Color color;
  final double headingDegrees;
  final double? accuracyDegrees;
  final bool isGpsHeading;

  const LocatedMarker({
    super.key,
    required this.color,
    this.headingDegrees = 0.0,
    this.accuracyDegrees,
    this.isGpsHeading = false,
  });

  @override
  State<LocatedMarker> createState() => _LocatedMarkerState();
}

class _LocatedMarkerState extends State<LocatedMarker>
    with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  Duration _lastTick = Duration.zero;

  late double _currentRadians;
  late double _targetRadians;

  @override
  void initState() {
    super.initState();
    _currentRadians = _degToRad(widget.headingDegrees);
    _targetRadians = _currentRadians;
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant LocatedMarker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.headingDegrees != oldWidget.headingDegrees) {
      _updateTarget(widget.headingDegrees);
    }
  }

  double _degToRad(double deg) =>
      HeadingFusion.normalizeDegrees(deg) * math.pi / 180.0;

  double _shortestAngleDelta(double from, double to) {
    var diff = (to - from) % (2 * math.pi);
    if (diff > math.pi) diff -= 2 * math.pi;
    if (diff < -math.pi) diff += 2 * math.pi;
    return diff;
  }

  void _updateTarget(double degrees) {
    final nextRad = _degToRad(degrees);
    final delta = _shortestAngleDelta(_currentRadians, nextRad);
    _targetRadians = _currentRadians + delta;

    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      setState(() => _currentRadians = _targetRadians);
      return;
    }

    if (!(_ticker?.isActive ?? false)) {
      _lastTick = Duration.zero;
      _ticker?.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 1 / 60.0
        : ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.001, 0.05);
    _lastTick = elapsed;

    final remaining = _targetRadians - _currentRadians;
    if (remaining.abs() < 0.002) {
      _ticker?.stop();
      setState(() => _currentRadians = _targetRadians);
      return;
    }

    // Frame-rate-independent exponential smoothing for fluid rotation.
    final t = 1.0 - math.exp(-16.0 * dt);
    setState(() {
      _currentRadians += remaining * t;
    });
  }

  @override
  void dispose() {
    _ticker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final coneHalfAngle = HeadingFusion.coneHalfAngleRadians(
      accuracyDegrees: widget.accuracyDegrees,
      isGpsHeading: widget.isGpsHeading,
    );
    return CustomPaint(
      size: const Size(56, 56),
      painter: _StaticDotPainter(
        color: widget.color,
        headingRadians: _currentRadians,
        coneHalfAngleRadians: coneHalfAngle,
      ),
    );
  }
}

class _StaticDotPainter extends CustomPainter {
  final Color color;
  final double headingRadians;
  final double coneHalfAngleRadians;

  const _StaticDotPainter({
    required this.color,
    required this.headingRadians,
    required this.coneHalfAngleRadians,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const dotOuterRadius = 9.0;
    const dotInnerRadius = 5.8;

    // Soft directional field-of-view cone + tiny arrow (0 rad = North).
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(headingRadians);

    const coneRadius = 26.0;
    final coneRect = Rect.fromCircle(center: Offset.zero, radius: coneRadius);
    final conePaint = Paint()
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: 0.30),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(coneRect);
    canvas.drawArc(
      coneRect,
      -math.pi / 2 - coneHalfAngleRadians,
      coneHalfAngleRadians * 2,
      true,
      conePaint,
    );

    final tipY = -dotOuterRadius - 6.0;
    final baseY = -dotOuterRadius - 0.5;
    const halfWidth = 4.2;

    final arrowPath = Path()
      ..moveTo(0, tipY)
      ..lineTo(halfWidth, baseY)
      ..lineTo(0, baseY - 1.4)
      ..lineTo(-halfWidth, baseY)
      ..close();

    canvas.drawPath(
      arrowPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(
      arrowPath,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
    canvas.restore();

    // Subtle drop shadow
    canvas.drawCircle(
      center + const Offset(0, 1.5),
      dotOuterRadius,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );

    // White outer ring
    canvas.drawCircle(
      center,
      dotOuterRadius,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );

    // Accent core
    canvas.drawCircle(
      center,
      dotInnerRadius,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_StaticDotPainter old) =>
      old.color != color ||
      old.headingRadians != headingRadians ||
      old.coneHalfAngleRadians != coneHalfAngleRadians;
}

// ─────────────────────────────────────────────────────────────────────────────
// LOCATING OVERLAY  (full-canvas radar/sonar sweep)
// Used by live_run_map.dart as a Stack overlay while GPS is being acquired.
// ─────────────────────────────────────────────────────────────────────────────

class LocatingOverlay extends StatefulWidget {
  final Color color;
  const LocatingOverlay({super.key, required this.color});

  @override
  State<LocatingOverlay> createState() => _LocatingOverlayState();
}

class _LocatingOverlayState extends State<LocatingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, child) => CustomPaint(
        painter: _RadarPainter(
          sweep: _ctrl.value,
          color: widget.color,
        ),
        child: child,
      ),
      child: const SizedBox.expand(),
    );
  }
}

/// Draws a radar/sonar sweep on the full canvas:
///   • 4 concentric dotted circles (grid)
///   • A rotating luminous sweep beam
///   • A trailing fade behind the beam
///   • A pulsing center dot
class _RadarPainter extends CustomPainter {
  final double sweep; // 0 → 1
  final Color color;
  const _RadarPainter({required this.sweep, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = (size.shortestSide / 2) * 0.78;
    final angle = sweep * 2 * math.pi - math.pi / 2;

    // ── subtle dark vignette ──────────────────────────────────────────────
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = Colors.black.withValues(alpha: 0.14),
    );

    // ── concentric dotted rings ───────────────────────────────────────────
    const ringCount = 4;
    const dotCount = 36;
    const dotRadius = 1.3;

    for (int r = 1; r <= ringCount; r++) {
      final ringR = maxR * (r / ringCount);
      final ringAlpha = 0.12 + (r / ringCount) * 0.10;

      final dotPaint = Paint()
        ..color = color.withValues(alpha: ringAlpha)
        ..style = PaintingStyle.fill;

      for (int d = 0; d < dotCount; d++) {
        final a = (d / dotCount) * 2 * math.pi;
        canvas.drawCircle(
          Offset(center.dx + ringR * math.cos(a),
              center.dy + ringR * math.sin(a)),
          dotRadius,
          dotPaint,
        );
      }
    }

    // ── cross-hair lines ──────────────────────────────────────────────────
    final crossPaint = Paint()
      ..color = color.withValues(alpha: 0.08)
      ..strokeWidth = 0.8;
    canvas.drawLine(
        Offset(center.dx - maxR, center.dy),
        Offset(center.dx + maxR, center.dy),
        crossPaint);
    canvas.drawLine(
        Offset(center.dx, center.dy - maxR),
        Offset(center.dx, center.dy + maxR),
        crossPaint);

    // ── sweep trail (gradient arc behind the beam) ────────────────────────
    const trailArc = math.pi * 0.6;
    const trailSteps = 18;
    for (int i = 0; i < trailSteps; i++) {
      final t = i / trailSteps;
      final trailAlpha = 0.22 * t * t; // quadratic fade
      final trailAngle = angle - trailArc * (1.0 - t);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: maxR * 0.55),
        trailAngle - trailArc / trailSteps,
        trailArc / trailSteps,
        true,
        Paint()
          ..color = color.withValues(alpha: trailAlpha)
          ..style = PaintingStyle.fill,
      );
    }

    // ── beam line ─────────────────────────────────────────────────────────
    final beamEnd = Offset(
      center.dx + maxR * math.cos(angle),
      center.dy + maxR * math.sin(angle),
    );

    // Glow behind the line
    canvas.drawLine(
      center,
      beamEnd,
      Paint()
        ..color = color.withValues(alpha: 0.25)
        ..strokeWidth = 8.0
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    // Sharp bright line
    canvas.drawLine(
      center,
      beamEnd,
      Paint()
        ..color = color.withValues(alpha: 0.80)
        ..strokeWidth = 1.5,
    );

    // ── pulsing center dot ────────────────────────────────────────────────
    final pulse = 0.5 + 0.5 * math.sin(sweep * 4 * math.pi);
    canvas.drawCircle(
      center,
      5.0 + 2.5 * pulse,
      Paint()
        ..color = color.withValues(alpha: 0.45 * pulse)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      center,
      3.5,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.92)
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.sweep != sweep || old.color != color;
}
