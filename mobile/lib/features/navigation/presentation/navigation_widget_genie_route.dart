import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// One horizontal row slice of the macOS-style Genie deformation mesh.
@immutable
class GenieRowSlice {
  const GenieRowSlice({
    required this.left,
    required this.right,
    required this.y,
    required this.u,
  });

  final double left;
  final double right;
  final double y;

  /// Normalized vertical source coordinate in `[0, 1]` (0 = top, 1 = bottom).
  final double u;

  double get width => right - left;
  double get centerX => (left + right) * 0.5;
}

/// Computes a smooth cubic-out curve for `t` in `[0, 1]`.
double _easeOutCubic(double t) {
  final x = t.clamp(0.0, 1.0);
  return 1.0 - _pow3(1.0 - x);
}

/// Quintic smootherstep (C2 continuous: zero 1st and 2nd derivatives at ends)
/// for a silky-smooth S-curve funnel and slide without velocity kinks.
double _smootherstep(double t) {
  final x = t.clamp(0.0, 1.0);
  return x * x * x * (x * (x * 6.0 - 15.0) + 10.0);
}

double _pow3(double v) => v * v * v;

/// Pure 2-phase macOS Genie mesh calculation for a single normalized row `u`.
///
/// - [surfaceSize]: full bounds of the screen/route being warped.
/// - [targetRect]: target FAB bounds in the same coordinate space.
/// - [u]: normalized row index on the source surface (`0.0` top → `1.0` bottom).
/// - [closeProgress]: `0.0` fully open screen → `1.0` fully sucked into [targetRect].
///
/// Phase 1 (funnel/pinch): bottom edge races to anchor onto [targetRect] while
/// the sides curve inward along a smooth S-curve neck.
/// Phase 2 (suck/slide): top edge accelerates downward through the funnel until
/// every row converges exactly onto [targetRect].
GenieRowSlice computeGenieRowSlice({
  required Size surfaceSize,
  required Rect targetRect,
  required double u,
  required double closeProgress,
}) {
  final clampedU = u.clamp(0.0, 1.0);
  final p = closeProgress.clamp(0.0, 1.0);

  if (p == 0.0) {
    return GenieRowSlice(
      left: 0.0,
      right: surfaceSize.width,
      y: clampedU * surfaceSize.height,
      u: clampedU,
    );
  }
  final centerX = targetRect.center.dx;
  final centerY = targetRect.center.dy;

  if (p == 1.0) {
    return GenieRowSlice(
      left: centerX,
      right: centerX,
      y: centerY,
      u: clampedU,
    );
  }

  // Phase 1: smoothly pinch sides to a point at the FAB center and anchor
  // the bottom edge with overlapping C2 curves (no hard start/stop kinks).
  final pinchT = _smootherstep(p / 0.62);
  final bottomAnchorT = _easeOutCubic(p / 0.58);

  // Phase 2: smoothly slide the top edge downward through the funnel.
  final slideT = _smootherstep((p - 0.04) / 0.96);

  final topY = ui.lerpDouble(0.0, centerY, slideT)!;
  final bottomY = ui.lerpDouble(surfaceSize.height, centerY, bottomAnchorT)!;
  final y = ui.lerpDouble(topY, bottomY, clampedU)!;

  final normalizedY = surfaceSize.height > 0.0
      ? (y / surfaceSize.height).clamp(0.0, 1.0)
      : clampedU;
  final funnelCurve = _smootherstep(normalizedY);

  // Keep the top wide during Phase 1, then converge every row to a point at
  // the FAB center as slideT reaches 1.0.
  final effectiveNeck = ui.lerpDouble(funnelCurve, 1.0, slideT)!;
  final pinchWeight = (pinchT * effectiveNeck).clamp(0.0, 1.0);

  final left = ui.lerpDouble(0.0, centerX, pinchWeight)!;
  final right = ui.lerpDouble(surfaceSize.width, centerX, pinchWeight)!;

  return GenieRowSlice(left: left, right: right, y: y, u: clampedU);
}

/// Computes the genie funnel silhouette path for fallback clipping when no
/// raster snapshot is ready yet.
Path buildGenieFunnelPath({
  required Size surfaceSize,
  required Rect targetRect,
  required double closeProgress,
  int steps = 36,
}) {
  final path = Path();
  if (steps < 2 || surfaceSize.isEmpty) {
    return path..addRect(Offset.zero & surfaceSize);
  }

  final leftPoints = <Offset>[];
  final rightPoints = <Offset>[];
  for (var i = 0; i <= steps; i++) {
    final slice = computeGenieRowSlice(
      surfaceSize: surfaceSize,
      targetRect: targetRect,
      u: i / steps,
      closeProgress: closeProgress,
    );
    leftPoints.add(Offset(slice.left, slice.y));
    rightPoints.add(Offset(slice.right, slice.y));
  }

  path.moveTo(leftPoints.first.dx, leftPoints.first.dy);
  for (var i = 1; i < leftPoints.length; i++) {
    path.lineTo(leftPoints[i].dx, leftPoints[i].dy);
  }
  for (var i = rightPoints.length - 1; i >= 0; i--) {
    path.lineTo(rightPoints[i].dx, rightPoints[i].dy);
  }
  path.close();
  return path;
}

/// Opacity multiplier that fades the warped silhouette into the FAB at the
/// very end of the close animation (or in at the very start of open).
double computeGenieOpacity(double closeProgress) {
  final p = closeProgress.clamp(0.0, 1.0);
  if (p <= 0.78) return 1.0;
  final t = ((p - 0.78) / 0.22).clamp(0.0, 1.0);
  return 1.0 - _smootherstep(t);
}

/// Route transition widget that renders a pixel-warped macOS-style Genie
/// effect into and out of [targetRect].
///
/// Captures a `RepaintBoundary` snapshot when the route settles (or when
/// reversing starts if none exists yet) and warps it with `ui.Vertices` and
/// `ui.ImageShader`. When no snapshot is available (initial forward open,
/// interrupted mid-open, or widget tests), falls back to a genie-shaped
/// `ClipPath` funnel so the frame is never blank.
class GenieRouteTransition extends StatefulWidget {
  const GenieRouteTransition({
    super.key,
    required this.animation,
    required this.targetRect,
    required this.child,
    this.reducedMotion = false,
  });

  final Animation<double> animation;
  final Rect targetRect;
  final Widget child;
  final bool reducedMotion;

  @override
  State<GenieRouteTransition> createState() => _GenieRouteTransitionState();
}

class _GenieRouteTransitionState extends State<GenieRouteTransition> {
  final GlobalKey _boundaryKey = GlobalKey();
  ui.Image? _snapshot;
  bool _captureInFlight = false;
  int _snapshotGeneration = 0;

  @override
  void initState() {
    super.initState();
    widget.animation.addStatusListener(_handleStatusChanged);
    if (widget.animation.status == AnimationStatus.completed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _captureSnapshot());
    }
  }

  @override
  void didUpdateWidget(covariant GenieRouteTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_handleStatusChanged);
      widget.animation.addStatusListener(_handleStatusChanged);
    }
  }

  @override
  void dispose() {
    _snapshotGeneration++;
    widget.animation.removeStatusListener(_handleStatusChanged);
    _disposeSnapshot();
    super.dispose();
  }

  void _handleStatusChanged(AnimationStatus status) {
    if (widget.reducedMotion) return;
    if (status == AnimationStatus.completed ||
        status == AnimationStatus.reverse) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _captureSnapshot());
    } else if (status == AnimationStatus.dismissed) {
      _disposeSnapshot();
    }
  }

  void _disposeSnapshot() {
    final image = _snapshot;
    _snapshot = null;
    image?.dispose();
  }

  Future<void> _captureSnapshot() async {
    if (!mounted ||
        _captureInFlight ||
        widget.reducedMotion ||
        widget.animation.status == AnimationStatus.dismissed) {
      return;
    }
    final boundary =
        _boundaryKey.currentContext?.findRenderObject()
            as RenderRepaintBoundary?;
    if (boundary == null || !boundary.hasSize || boundary.size.isEmpty) return;

    var needsPaint = false;
    assert(() {
      needsPaint = boundary.debugNeedsPaint;
      return true;
    }());
    if (needsPaint) return;

    final generation = _snapshotGeneration;
    _captureInFlight = true;
    try {
      final pixelRatio = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 2.5);
      final captured = await boundary.toImage(pixelRatio: pixelRatio);
      if (!mounted ||
          generation != _snapshotGeneration ||
          widget.animation.status == AnimationStatus.dismissed) {
        captured.dispose();
        return;
      }
      _disposeSnapshot();
      setState(() => _snapshot = captured);
    } catch (_) {
      // Keep rendering via the existing snapshot or ClipPath fallback.
    } finally {
      _captureInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.reducedMotion) return widget.child;

    return AnimatedBuilder(
      animation: widget.animation,
      builder: (context, child) {
        final closeProgress = (1.0 - widget.animation.value).clamp(0.0, 1.0);
        final isSettledOpen = closeProgress <= 0.001;
        final opacity = computeGenieOpacity(closeProgress);
        final snapshot = _snapshot;
        final useMeshWarp = !isSettledOpen && snapshot != null;
        final useClipFallback = !isSettledOpen && snapshot == null;

        Widget liveChild = RepaintBoundary(key: _boundaryKey, child: child);
        if (useClipFallback) {
          liveChild = Opacity(
            opacity: opacity,
            child: ClipPath(
              clipper: _GenieFunnelClipper(
                targetRect: widget.targetRect,
                closeProgress: closeProgress,
              ),
              child: liveChild,
            ),
          );
        }

        if (!useMeshWarp) {
          return IgnorePointer(
            ignoring: !isSettledOpen,
            child: liveChild,
          );
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            Opacity(
              opacity: 0.0,
              child: IgnorePointer(child: liveChild),
            ),
            IgnorePointer(
              child: opacity < 0.999
                  ? Opacity(
                      opacity: opacity,
                      child: CustomPaint(
                        painter: _GenieMeshPainter(
                          image: snapshot,
                          targetRect: widget.targetRect,
                          closeProgress: closeProgress,
                        ),
                      ),
                    )
                  : CustomPaint(
                      painter: _GenieMeshPainter(
                        image: snapshot,
                        targetRect: widget.targetRect,
                        closeProgress: closeProgress,
                      ),
                    ),
            ),
          ],
        );
      },
      child: widget.child,
    );
  }
}

class _GenieFunnelClipper extends CustomClipper<Path> {
  const _GenieFunnelClipper({
    required this.targetRect,
    required this.closeProgress,
  });

  final Rect targetRect;
  final double closeProgress;

  @override
  Path getClip(Size size) {
    return buildGenieFunnelPath(
      surfaceSize: size,
      targetRect: targetRect,
      closeProgress: closeProgress,
    );
  }

  @override
  bool shouldReclip(covariant _GenieFunnelClipper oldClipper) {
    return oldClipper.closeProgress != closeProgress ||
        oldClipper.targetRect != targetRect;
  }
}

class _GenieMeshPainter extends CustomPainter {
  const _GenieMeshPainter({
    required this.image,
    required this.targetRect,
    required this.closeProgress,
  });

  static const int _rows = 28;
  static const int _cols = 4;
  static final Float64List _identityMatrix = Matrix4.identity().storage;

  final ui.Image image;
  final Rect targetRect;
  final double closeProgress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final vertexCount = (_rows + 1) * (_cols + 1);
    final positions = Float32List(vertexCount * 2);
    final textureCoords = Float32List(vertexCount * 2);
    final imageWidth = image.width.toDouble();
    final imageHeight = image.height.toDouble();

    var vIndex = 0;
    for (var r = 0; r <= _rows; r++) {
      final u = r / _rows;
      final slice = computeGenieRowSlice(
        surfaceSize: size,
        targetRect: targetRect,
        u: u,
        closeProgress: closeProgress,
      );
      final srcY = u * imageHeight;
      for (var c = 0; c <= _cols; c++) {
        final tx = c / _cols;
        positions[vIndex] = ui.lerpDouble(slice.left, slice.right, tx)!;
        positions[vIndex + 1] = slice.y;
        textureCoords[vIndex] = tx * imageWidth;
        textureCoords[vIndex + 1] = srcY;
        vIndex += 2;
      }
    }

    final indices = Uint16List(_rows * _cols * 6);
    var iIndex = 0;
    const stride = _cols + 1;
    for (var r = 0; r < _rows; r++) {
      for (var c = 0; c < _cols; c++) {
        final topLeft = r * stride + c;
        final topRight = topLeft + 1;
        final bottomLeft = topLeft + stride;
        final bottomRight = bottomLeft + 1;

        indices[iIndex++] = topLeft;
        indices[iIndex++] = topRight;
        indices[iIndex++] = bottomLeft;

        indices[iIndex++] = topRight;
        indices[iIndex++] = bottomRight;
        indices[iIndex++] = bottomLeft;
      }
    }

    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: textureCoords,
      indices: indices,
    );
    final shader = ui.ImageShader(
      image,
      TileMode.clamp,
      TileMode.clamp,
      _identityMatrix,
    );
    try {
      final paint = Paint()
        ..isAntiAlias = true
        ..filterQuality = FilterQuality.low
        ..shader = shader;
      canvas.drawVertices(vertices, BlendMode.srcOver, paint);
    } finally {
      shader.dispose();
      vertices.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _GenieMeshPainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.targetRect != targetRect ||
        oldDelegate.closeProgress != closeProgress;
  }
}
