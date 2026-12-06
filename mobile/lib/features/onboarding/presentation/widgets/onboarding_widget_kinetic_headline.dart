import 'package:flutter/material.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

/// A single typographic line in an onboarding kinetic headline.
class OnboardingKineticLine {
  const OnboardingKineticLine({
    required this.text,
    this.isAccent = false,
  });

  final String text;
  final bool isAccent;
}

/// Masked kinetic display headline that reveals each line with a staggered
/// vertical clip-reveal and subtle optical tracking settle when active.
///
/// Respects [MediaQuery.disableAnimationsOf] by falling back to a short
/// opacity cross-fade with zero translation or tracking motion.
class OnboardingKineticHeadline extends StatefulWidget {
  const OnboardingKineticHeadline({
    super.key,
    required this.lines,
    required this.colors,
    required this.isActive,
    this.pageOffset = 0.0,
    this.fontSize = 48.0,
  });

  final List<OnboardingKineticLine> lines;
  final AppColors colors;
  final bool isActive;
  final double pageOffset;
  final double fontSize;

  @override
  State<OnboardingKineticHeadline> createState() =>
      _OnboardingKineticHeadlineState();
}

class _OnboardingKineticHeadlineState extends State<OnboardingKineticHeadline>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    if (widget.isActive) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant OnboardingKineticHeadline oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _controller.forward(from: 0.0);
    } else if (!widget.isActive && oldWidget.isActive) {
      _controller.reset();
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
    final baseStyle = AppTextStyles.displayLarge(
      color: widget.colors.textPrimary,
    ).copyWith(
      fontSize: widget.fontSize,
      height: 0.94,
    );

    if (reduceMotion) {
      return AnimatedOpacity(
        opacity: widget.isActive ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 160),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final line in widget.lines)
              Text(
                line.text,
                style: baseStyle.copyWith(
                  color: line.isAccent
                      ? widget.colors.accent
                      : widget.colors.textPrimary,
                  letterSpacing: -0.6,
                ),
              ),
          ],
        ),
      );
    }

    final lineCount = widget.lines.length.clamp(1, 6);
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < widget.lines.length; i++)
              _buildKineticLine(
                line: widget.lines[i],
                index: i,
                total: lineCount,
                baseStyle: baseStyle,
              ),
          ],
        );
      },
    );
  }

  Widget _buildKineticLine({
    required OnboardingKineticLine line,
    required int index,
    required int total,
    required TextStyle baseStyle,
  }) {
    final start = (index * 0.14).clamp(0.0, 0.55);
    final end = (start + 0.58).clamp(start + 0.1, 1.0);
    final t = CurvedAnimation(
      parent: _controller,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    ).value;

    // Subtle optical tracking settle from expanded (+2.4) down to tight (-0.6).
    final letterSpacing = 2.4 - (3.0 * t);
    // Horizontal parallax depth increases slightly per line during swipe.
    final parallaxX = widget.pageOffset * (14.0 + index * 6.0);
    final slideY = (1.0 - t) * 28.0;

    return ClipRect(
      child: Transform.translate(
        offset: Offset(parallaxX, slideY),
        child: Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Text(
            line.text,
            style: baseStyle.copyWith(
              color: line.isAccent
                  ? widget.colors.accent
                  : widget.colors.textPrimary,
              letterSpacing: letterSpacing,
            ),
          ),
        ),
      ),
    );
  }
}

/// Staggered masked reveal for secondary onboarding copy (badges, descriptions,
/// and cards) synchronized to [isActive].
class OnboardingKineticReveal extends StatefulWidget {
  const OnboardingKineticReveal({
    super.key,
    required this.isActive,
    required this.child,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 420),
    this.offsetY = 14.0,
    this.pageOffset = 0.0,
    this.parallaxFactor = 0.0,
  });

  final bool isActive;
  final Widget child;
  final Duration delay;
  final Duration duration;
  final double offsetY;
  final double pageOffset;
  final double parallaxFactor;

  @override
  State<OnboardingKineticReveal> createState() =>
      _OnboardingKineticRevealState();
}

class _OnboardingKineticRevealState extends State<OnboardingKineticReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration + widget.delay,
    );
    if (widget.isActive) {
      _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant OnboardingKineticReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _controller.forward(from: 0.0);
    } else if (!widget.isActive && oldWidget.isActive) {
      _controller.reset();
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
    if (reduceMotion) {
      return AnimatedOpacity(
        opacity: widget.isActive ? 1.0 : 0.0,
        duration: const Duration(milliseconds: 160),
        child: widget.child,
      );
    }

    final totalMs = (widget.duration + widget.delay).inMilliseconds;
    final start = totalMs > 0 ? widget.delay.inMilliseconds / totalMs : 0.0;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = CurvedAnimation(
          parent: _controller,
          curve: Interval(start.clamp(0.0, 0.9), 1.0, curve: Curves.easeOutCubic),
        ).value;

        return Transform.translate(
          offset: Offset(
            widget.pageOffset * widget.parallaxFactor,
            (1.0 - t) * widget.offsetY,
          ),
          child: Opacity(
            opacity: t.clamp(0.0, 1.0),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
