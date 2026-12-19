import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';
import '../../domain/heatmap_entity_route.dart';
import '../../state_management/heatmap_bloc_map.dart';
import '../heatmap_route_activities_screen.dart';

/// Fluid, interruptible bottom sheet styled after Apple's sheet and motion
/// principles while strictly using the app's [AppColors] and [AppTextStyles]:
/// - Enters with a critically damped spring (`damping 1.0`, no overshoot)
/// - 1:1 vertical drag tracking with upward rubber-banding
/// - Velocity handoff + momentum projection on release
/// - Zero per-frame widget rebuilds or blur shader reallocation
class HeatmapRouteDropdown extends StatefulWidget {
  const HeatmapRouteDropdown({
    super.key,
    required this.colors,
    required this.route,
    required this.isVisible,
    required this.onClose,
    required this.onDismissed,
  });

  final AppColors colors;
  final HeatmapRouteMatch route;
  final bool isVisible;
  final VoidCallback onClose;
  final VoidCallback onDismissed;

  @override
  State<HeatmapRouteDropdown> createState() => _HeatmapRouteDropdownState();
}

class _HeatmapRouteDropdownState extends State<HeatmapRouteDropdown>
    with SingleTickerProviderStateMixin {
  final GlobalKey _sheetKey = GlobalKey();
  late final AnimationController _controller;
  double _sheetHeight = 290.0;
  bool _isDismissing = false;

  // Constant cached blur avoids recreating GPU shaders on animation ticks.
  static final ImageFilter _backdropBlur = ImageFilter.blur(
    sigmaX: 20,
    sigmaY: 20,
  );

  // Critically damped default (no overshoot on enter/settle).
  static const _settleSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 41.0,
  );

  // Slightly under-damped for momentum-driven drag release.
  static const _flickSpring = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 31.0,
  );

  @override
  void initState() {
    super.initState();
    _controller = AnimationController.unbounded(
      vsync: this,
      value: _sheetHeight,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureSheetHeight();
      if (!widget.isVisible) {
        widget.onDismissed();
        return;
      }
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 0.0;
        return;
      }
      _controller.value = _sheetHeight;
      _animateTo(0.0, spring: _settleSpring);
    });
  }

  @override
  void didUpdateWidget(covariant HeatmapRouteDropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible && !widget.isVisible) {
      _playHideAnimation();
    } else if (!oldWidget.isVisible && widget.isVisible) {
      _isDismissing = false;
      _controller.stop();
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 0.0;
      } else {
        _animateTo(0.0, spring: _settleSpring);
      }
    }
  }

  void _measureSheetHeight() {
    final box = _sheetKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.size.height > 0) {
      _sheetHeight = box.size.height;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _animateTo(
    double target, {
    required SpringDescription spring,
    double velocity = 0.0,
    VoidCallback? onComplete,
  }) {
    final simulation = SpringSimulation(
      spring,
      _controller.value,
      target,
      velocity,
    );
    _controller.animateWith(simulation).whenCompleteOrCancel(() {
      if (mounted && onComplete != null) onComplete();
    });
  }

  /// Apple's rubber-banding curve for pulling past the top edge.
  double _rubberband(double overshoot, double dimension) {
    const c = 0.55;
    return (overshoot * dimension * c) / (dimension + c * overshoot.abs());
  }

  /// Apple's momentum projection formula from *Designing Fluid Interfaces*.
  double _project(double velocityPxPerSec) {
    const decelerationRate = 0.992;
    return (velocityPxPerSec / 1000.0) *
        decelerationRate /
        (1.0 - decelerationRate);
  }

  void _onDragStart(DragStartDetails _) {
    _measureSheetHeight();
    _controller.stop();
    _isDismissing = false;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final next = _controller.value + details.delta.dy;
    _controller.value = next < 0 ? _rubberband(next, _sheetHeight) : next;
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.velocity.pixelsPerSecond.dy;
    final projected = _controller.value + _project(velocity);

    if (projected > _sheetHeight * 0.42 || velocity > 700) {
      _dismiss(velocity: velocity);
    } else {
      _animateTo(
        0.0,
        spring: velocity.abs() > 200 ? _flickSpring : _settleSpring,
        velocity: velocity,
      );
    }
  }

  void _dismiss({double velocity = 0.0}) {
    if (_isDismissing) return;
    context.read<HapticsCubit>().lightImpact();
    _playHideAnimation(velocity: velocity, notifyParent: true);
  }

  void _playHideAnimation({double velocity = 0.0, bool notifyParent = false}) {
    if (_isDismissing) return;
    _isDismissing = true;
    _measureSheetHeight();
    _controller.stop();

    void finish() {
      if (!mounted) return;
      if (notifyParent) widget.onClose();
      widget.onDismissed();
    }

    if (MediaQuery.disableAnimationsOf(context)) {
      finish();
      return;
    }

    final target = _sheetHeight + 36;
    if (velocity > 350) {
      // Flick release: keep momentum with a snappy spring.
      final durationMs = ((target - _controller.value).clamp(40.0, 400.0) /
              (velocity / 1000.0))
          .clamp(140.0, 240.0)
          .round();
      _controller
          .animateTo(
            target,
            duration: Duration(milliseconds: durationMs),
            curve: Curves.easeOutCubic,
          )
          .whenCompleteOrCancel(() {
            if (_isDismissing) finish();
          });
      return;
    }

    _controller
        .animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeInCubic,
        )
        .whenCompleteOrCancel(() {
          if (_isDismissing) finish();
        });
  }

  Future<void> _openActivities(BuildContext context) async {
    context.read<HapticsCubit>().lightImpact();
    final runs = await context
        .read<HeatmapBloc>()
        .loadRunsForRoute(widget.route.runIds);
    if (!context.mounted) return;
    AppNavigator.push(
      context,
      AppNavigator.materialPageRoute(
        builder: (_) => HeatmapRouteActivitiesScreen(runs: runs),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final route = widget.route;
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final unit = RunFormatUtils.getUnitString(useMiles);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final bestPaceText = route.bestPaceSPerKm != null
        ? RunFormatUtils.formatPaceSeconds(
            route.bestPaceSPerKm!,
            useMiles: useMiles,
          )
        : '—';
    final longestText = RunFormatUtils.formatDistance(
      route.longestDistanceM,
      useMiles,
    );
    final elevationText = route.maxElevationM != null
        ? (useMiles
              ? '${(route.maxElevationM! * 3.28084).round()}'
              : '${route.maxElevationM!.round()}')
        : '—';
    final elevationUnit = useMiles ? 'ft' : 'm';

    final sheetContent = RepaintBoundary(
      key: _sheetKey,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.14),
              blurRadius: 28,
              offset: const Offset(0, -6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: _backdropBlur,
            child: Container(
              padding: EdgeInsets.fromLTRB(22, 10, 22, bottomInset + 20),
              decoration: BoxDecoration(
                color: colors.surface.withValues(alpha: isDark ? 0.86 : 0.92),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.10)
                      : colors.border.withValues(alpha: 0.6),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: colors.textSecondary.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Route Summary',
                        style: AppTextStyles.headline(
                          color: colors.textPrimary,
                        ).copyWith(
                          fontSize: 20,
                          letterSpacing: -0.3,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${route.count} ${route.count == 1 ? 'activity' : 'activities'} on this route',
                        style: AppTextStyles.bodyMedium(
                          color: colors.textSecondary,
                        ).copyWith(fontSize: 13),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  IntrinsicHeight(
                    child: Row(
                      children: [
                        Expanded(
                          child: _MetricColumn(
                            label: 'BEST PACE',
                            value: bestPaceText,
                            unit: route.bestPaceSPerKm != null ? '/$unit' : '',
                            colors: colors,
                          ),
                        ),
                        VerticalDivider(
                          width: 24,
                          thickness: 1,
                          indent: 4,
                          endIndent: 4,
                          color: colors.border.withValues(alpha: 0.55),
                        ),
                        Expanded(
                          child: _MetricColumn(
                            label: 'LONGEST',
                            value: longestText,
                            unit: unit,
                            colors: colors,
                          ),
                        ),
                        VerticalDivider(
                          width: 24,
                          thickness: 1,
                          indent: 4,
                          endIndent: 4,
                          color: colors.border.withValues(alpha: 0.55),
                        ),
                        Expanded(
                          child: _MetricColumn(
                            label: 'ELEVATION',
                            value: elevationText,
                            unit: route.maxElevationM != null
                                ? elevationUnit
                                : '',
                            colors: colors,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  PressableScale(
                    onTap: () => _openActivities(context),
                    child: Container(
                      height: 52,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: colors.accent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'View Activities',
                            style: AppTextStyles.bodyLargeBold(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            PhosphorIcons.arrowRightBold,
                            size: 16,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragStart: _onDragStart,
      onVerticalDragUpdate: _onDragUpdate,
      onVerticalDragEnd: _onDragEnd,
      child: AnimatedBuilder(
        animation: _controller,
        child: sheetContent,
        builder: (_, child) => Transform.translate(
          offset: Offset(0, _controller.value),
          child: child,
        ),
      ),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.label,
    required this.value,
    required this.unit,
    required this.colors,
  });

  final String label;
  final String value;
  final String unit;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.label(color: colors.textSecondary).copyWith(
            fontSize: 10.5,
            letterSpacing: 0.7,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.displayStat(color: colors.textPrimary)
                    .copyWith(
                      fontSize: 28,
                      letterSpacing: -0.6,
                      height: 1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ),
            if (unit.isNotEmpty) ...[
              const SizedBox(width: 3),
              Text(
                unit,
                style: AppTextStyles.label(
                  color: colors.textSecondary,
                ).copyWith(fontSize: 12, fontWeight: FontWeight.w500),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
