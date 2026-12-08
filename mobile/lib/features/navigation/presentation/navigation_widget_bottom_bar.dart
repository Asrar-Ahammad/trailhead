import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../../shared/theme/app_colors.dart';
import '../domain/navigation_entity_main_tab.dart';
import 'navigation_widget_main_tab_bar.dart';

class NavigationBottomBar extends StatelessWidget {
  const NavigationBottomBar({
    super.key,
    required this.selectedTab,
    required this.isYouActivities,
    required this.colors,
    required this.onTabSelected,
    required this.actionVisible,
    required this.actionIcon,
    required this.actionTooltip,
    required this.onActionTap,
    this.youAvatarPath,
    this.actionBusy = false,
  });

  static const _height = 60.0;
  static const _actionSlotWidth = _height + 12.0;

  final MainTab selectedTab;
  final bool isYouActivities;
  final AppColors colors;
  final String? youAvatarPath;
  final ValueChanged<MainTab> onTabSelected;
  final bool actionVisible;
  final bool actionBusy;
  final IconData actionIcon;
  final String actionTooltip;
  final VoidCallback onActionTap;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final centerPill =
        !actionVisible &&
        (selectedTab == MainTab.record ||
            selectedTab == MainTab.you && !isYouActivities);
    final leadingInset = centerPill ? _actionSlotWidth / 2 : 0.0;
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 332),
        child: SizedBox(
          height: _height,
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              PositionedDirectional(
                end: 0,
                top: 0,
                bottom: 0,
                width: _height,
                child: _SpringNavActionFab(
                  visible: actionVisible,
                  busy: actionBusy,
                  colors: colors,
                  icon: actionIcon,
                  tooltip: actionTooltip,
                  onTap: onActionTap,
                ),
              ),
              AnimatedPositionedDirectional(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                start: leadingInset,
                end: _actionSlotWidth - leadingInset,
                top: 0,
                bottom: 0,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                      decoration: BoxDecoration(
                        color: colors.surfaceRaised.withValues(
                          alpha: isDarkMode ? 0.90 : 0.94,
                        ),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: colors.border.withValues(
                            alpha: isDarkMode ? 0.65 : 0.85,
                          ),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: isDarkMode ? 0.35 : 0.14,
                            ),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: NavigationTabBar(
                        selectedTab: selectedTab,
                        colors: colors,
                        youAvatarPath: youAvatarPath,
                        onTap: onTabSelected,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpringNavActionFab extends StatefulWidget {
  const _SpringNavActionFab({
    required this.visible,
    required this.colors,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.busy = false,
  });

  final bool visible;
  final AppColors colors;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool busy;

  @override
  State<_SpringNavActionFab> createState() => _SpringNavActionFabState();
}

class _SpringNavActionFabState extends State<_SpringNavActionFab>
    with SingleTickerProviderStateMixin {
  static final _showSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 360.0,
    ratio: 0.78,
  );
  static final _hideSpring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 420.0,
    ratio: 0.94,
  );

  late final AnimationController _controller;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: widget.visible ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant _SpringNavActionFab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) {
      final target = widget.visible ? 1.0 : 0.0;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.animateTo(
          target,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
        );
      } else {
        _controller.animateWith(
          SpringSimulation(
            widget.visible ? _showSpring : _hideSpring,
            _controller.value,
            target,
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final fabButton = Tooltip(
      message: widget.tooltip,
      child: GestureDetector(
        onTapDown: widget.busy ? null : (_) => setState(() => _pressed = true),
        onTapUp: widget.busy ? null : (_) => setState(() => _pressed = false),
        onTapCancel: widget.busy
            ? null
            : () => setState(() => _pressed = false),
        onTap: widget.busy ? null : widget.onTap,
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
            child: widget.busy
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
                : Icon(widget.icon, color: widget.colors.background, size: 24),
          ),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final rawT = _controller.value;
        if (rawT <= 0.001) return const SizedBox.shrink();

        final clampedT = rawT.clamp(0.0, 1.12);
        final normT = rawT.clamp(0.0, 1.0);
        final dx = reduceMotion
            ? 0.0
            : -NavigationBottomBar._actionSlotWidth * (1.0 - clampedT);
        final stretch = math.sin(math.pi * normT);
        final scaleX = reduceMotion
            ? 1.0
            : (0.72 + 0.28 * clampedT) + 0.16 * stretch;
        final scaleY = reduceMotion
            ? 1.0
            : (0.72 + 0.28 * clampedT) - 0.09 * stretch;
        final opacity = reduceMotion ? normT : (normT / 0.14).clamp(0.0, 1.0);

        return IgnorePointer(
          ignoring: !widget.visible,
          child: ExcludeSemantics(
            excluding: !widget.visible,
            child: Opacity(
              opacity: opacity,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (!reduceMotion && normT > 0.04 && normT < 0.88)
                    Positioned.fill(
                      child: Transform.flip(
                        flipX: isRtl,
                        child: CustomPaint(
                          painter: _GooeyGelBridgePainter(
                            progress: normT,
                            fabOffsetX: dx,
                            color: widget.colors.accent,
                          ),
                        ),
                      ),
                    ),
                  Transform.translate(
                    offset: Offset(isRtl ? -dx : dx, 0),
                    child: Transform.scale(
                      scaleX: scaleX,
                      scaleY: scaleY,
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      child: fabButton,
    );
  }
}

class _GooeyGelBridgePainter extends CustomPainter {
  const _GooeyGelBridgePainter({
    required this.progress,
    required this.fabOffsetX,
    required this.color,
  });

  final double progress;
  final double fabOffsetX;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centerY = size.height / 2;
    final fabCenterX = (size.width / 2) + fabOffsetX;
    // Anchor inside the navbar pill's right edge so the bridge is occluded cleanly.
    const anchorX = -26.0;
    if (fabCenterX <= anchorX + 4) return;

    final pinch = (1.0 - ((progress - 0.12) / 0.76).clamp(0.0, 1.0));
    final neckHalfHeight = 20.0 * pinch;
    if (neckHalfHeight <= 0.5) return;

    final midX = (anchorX + fabCenterX) / 2;
    const anchorHalfHeight = 24.0;
    final fabHalfHeight = 26.0 * (0.75 + 0.25 * progress);

    final path = Path()
      ..moveTo(anchorX, centerY - anchorHalfHeight)
      ..cubicTo(
        midX,
        centerY - neckHalfHeight,
        midX,
        centerY - neckHalfHeight,
        fabCenterX,
        centerY - fabHalfHeight,
      )
      ..lineTo(fabCenterX, centerY + fabHalfHeight)
      ..cubicTo(
        midX,
        centerY + neckHalfHeight,
        midX,
        centerY + neckHalfHeight,
        anchorX,
        centerY + anchorHalfHeight,
      )
      ..close();

    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _GooeyGelBridgePainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.fabOffsetX != fabOffsetX ||
      oldDelegate.color != color;
}
