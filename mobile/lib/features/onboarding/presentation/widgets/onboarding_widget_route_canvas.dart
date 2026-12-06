import 'package:flutter/material.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// Animated GPS route loop for the onboarding welcome hook.
/// Draws itself progressively when active and respects reduced motion.
class OnboardingRouteCanvas extends StatefulWidget {
  const OnboardingRouteCanvas({
    super.key,
    required this.colors,
    required this.isActive,
  });

  final AppColors colors;
  final bool isActive;

  @override
  State<OnboardingRouteCanvas> createState() => _OnboardingRouteCanvasState();
}

class _OnboardingRouteCanvasState extends State<OnboardingRouteCanvas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    if (widget.isActive) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant OnboardingRouteCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _controller.forward(from: 0.0);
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
    return Container(
      height: 210,
      width: double.infinity,
      decoration: BoxDecoration(
        color: widget.colors.surfaceRaised,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: widget.colors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final progress = reduceMotion
                    ? 1.0
                    : Curves.easeOutCubic.transform(_controller.value);
                return CustomPaint(
                  painter: _RouteLoopPainter(
                    colors: widget.colors,
                    progress: progress,
                  ),
                );
              },
            ),
          ),
          Positioned(
            left: 16,
            top: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: widget.colors.surface.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: widget.colors.border),
              ),
              child: Text(
                'LIVE GPS TRACE // 5.24 KM',
                style: AppTextStyles.retroLabel(
                  color: widget.colors.textSecondary,
                ).copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 14,
            child: Text(
              '4\'32" /KM',
              style: AppTextStyles.displayMedium(
                color: widget.colors.accent,
              ).copyWith(
                fontSize: 24,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteLoopPainter extends CustomPainter {
  const _RouteLoopPainter({
    required this.colors,
    required this.progress,
  });

  final AppColors colors;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    // Subtle background grid hairlines
    final gridPaint = Paint()
      ..color = colors.border.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    const step = 36.0;
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final w = size.width;
    final h = size.height;
    final route = Path()
      ..moveTo(w * 0.14, h * 0.68)
      ..cubicTo(w * 0.22, h * 0.24, w * 0.42, h * 0.22, w * 0.50, h * 0.46)
      ..cubicTo(w * 0.58, h * 0.68, w * 0.72, h * 0.18, w * 0.86, h * 0.34)
      ..cubicTo(w * 0.94, h * 0.44, w * 0.80, h * 0.82, w * 0.56, h * 0.78)
      ..cubicTo(w * 0.36, h * 0.75, w * 0.26, h * 0.86, w * 0.14, h * 0.68);

    // Ghost full loop
    canvas.drawPath(
      route,
      Paint()
        ..color = colors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );

    if (progress <= 0) return;

    final metrics = route.computeMetrics().toList();
    if (metrics.isEmpty) return;
    final metric = metrics.first;
    final drawnLength = metric.length * progress.clamp(0.0, 1.0);
    final activePath = metric.extractPath(0, drawnLength);

    // Soft accent halo + crisp foreground trace
    canvas.drawPath(
      activePath,
      Paint()
        ..color = colors.accent.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      activePath,
      Paint()
        ..color = colors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );

    // Live runner beacon at tip
    final tangent = metric.getTangentForOffset(drawnLength);
    if (tangent != null) {
      canvas.drawCircle(
        tangent.position,
        9,
        Paint()..color = colors.accent.withValues(alpha: 0.25),
      );
      canvas.drawCircle(
        tangent.position,
        4.5,
        Paint()..color = colors.accent,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RouteLoopPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.colors != colors;
}
