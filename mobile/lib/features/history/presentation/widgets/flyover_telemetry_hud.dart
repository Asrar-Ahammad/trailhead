import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../run_tracking/application/run_format_utils.dart';
import '../../domain/flyover_timeline_model.dart';

/// Shows playback metrics over the flyover map with spring show/hide motion.
class FlyoverTelemetryHUD extends StatefulWidget {
  const FlyoverTelemetryHUD({
    super.key,
    required this.sample,
    required this.useMiles,
    required this.isVisible,
  });

  final FlyoverSample sample;
  final bool useMiles;
  final bool isVisible;

  @override
  State<FlyoverTelemetryHUD> createState() => _FlyoverTelemetryHUDState();
}

class _FlyoverTelemetryHUDState extends State<FlyoverTelemetryHUD>
    with SingleTickerProviderStateMixin {
  static const _spacing = 8.0;
  static const _minMetricWidth = 72.0;
  static const _valueSize = 16.0;
  static const _labelSize = 10.0;

  static final _spring = SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: 322.0,
    ratio: 1.0,
  );

  late final AnimationController _visibilityController;

  @override
  void initState() {
    super.initState();
    _visibilityController = AnimationController.unbounded(
      vsync: this,
      value: widget.isVisible ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(covariant FlyoverTelemetryHUD oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isVisible != widget.isVisible) {
      final target = widget.isVisible ? 1.0 : 0.0;
      if (MediaQuery.disableAnimationsOf(context)) {
        _visibilityController.animateTo(
          target,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      } else {
        _visibilityController.animateWith(
          SpringSimulation(
            _spring,
            _visibilityController.value,
            target,
            _visibilityController.velocity,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _visibilityController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final distanceUnit = RunFormatUtils.getUnitStringUpper(widget.useMiles);
    final paceSeconds =
        (widget.sample.paceSPerKm * (widget.useMiles ? 1.60934 : 1)).round();
    final pace =
        '${paceSeconds ~/ 60}:${(paceSeconds % 60).toString().padLeft(2, '0')}';
    final elevation =
        (widget.sample.elevationM * (widget.useMiles ? 3.28084 : 1)).round();
    final metrics = [
      (
        PhosphorIcons.path,
        'DISTANCE',
        RunFormatUtils.formatDistance(widget.sample.distanceM, widget.useMiles),
        distanceUnit,
        colors.accent,
      ),
      (PhosphorIcons.gauge, 'PACE', pace, '/$distanceUnit', colors.accent),
      (
        PhosphorIcons.timer,
        'TIME',
        RunFormatUtils.formatDuration(widget.sample.elapsedS),
        '',
        colors.textPrimary,
      ),
      (
        PhosphorIcons.mountains,
        'ELEVATION',
        '$elevation',
        widget.useMiles ? 'FT' : 'M',
        colors.accent,
      ),
    ];

    return AnimatedBuilder(
      animation: _visibilityController,
      builder: (context, child) {
        final t = _visibilityController.value.clamp(0.0, 1.0);
        if (t <= 0.001) return const SizedBox.shrink();
        return IgnorePointer(
          ignoring: !widget.isVisible,
          child: Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, reduceMotion ? 0 : (1.0 - t) * -10.0),
              child: Transform.scale(
                scale: reduceMotion ? 1.0 : (0.96 + 0.04 * t),
                alignment: Alignment.topCenter,
                child: child,
              ),
            ),
          ),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: BoxDecoration(
              color: colors.surface.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: colors.border.withValues(alpha: 0.35)),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final scale =
                    MediaQuery.textScalerOf(context).scale(_valueSize) /
                    _valueSize;
                final width = constraints.maxWidth;
                final columns =
                    width >= 4 * _minMetricWidth * scale + 3 * _spacing ? 4 : 2;
                final cellWidth = (width - (columns - 1) * _spacing) / columns;

                return Wrap(
                  spacing: _spacing,
                  runSpacing: 10,
                  children: [
                    for (final (icon, label, value, unit, accent) in metrics)
                      SizedBox(
                        width: cellWidth,
                        child: _buildMetric(
                          icon: icon,
                          label: label,
                          value: value,
                          unit: unit,
                          accent: accent,
                          muted: colors.textSecondary,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMetric({
    required IconData icon,
    required String label,
    required String value,
    required String unit,
    required Color accent,
    required Color muted,
  }) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 11, color: muted),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.spaceGrotesk(
                fontSize: _labelSize,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
                color: muted,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 3),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text.rich(
          TextSpan(
            text: value,
            children: [
              if (unit.isNotEmpty)
                TextSpan(
                  text: ' $unit',
                  style: TextStyle(
                    color: muted,
                    fontSize: _labelSize,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
          maxLines: 1,
          style: GoogleFonts.spaceGrotesk(
            fontSize: _valueSize,
            fontWeight: FontWeight.bold,
            color: accent,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    ],
  );
}
