import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../run_tracking/application/run_format_utils.dart';
import '../../domain/flyover_timeline_model.dart';

/// Shows playback metrics over the flyover map.
class FlyoverTelemetryHUD extends StatelessWidget {
  const FlyoverTelemetryHUD({
    super.key,
    required this.sample,
    required this.useMiles,
    required this.isVisible,
  });

  final FlyoverSample sample;
  final bool useMiles;
  final bool isVisible;

  static const _spacing = 8.0;
  static const _minMetricWidth = 72.0;
  static const _valueSize = 16.0;
  static const _labelSize = 10.0;

  @override
  Widget build(BuildContext context) {
    if (!isVisible) return const SizedBox.shrink();

    final colors = Theme.of(context).extension<AppColors>()!;
    final distanceUnit = RunFormatUtils.getUnitStringUpper(useMiles);
    final paceSeconds = (sample.paceSPerKm * (useMiles ? 1.60934 : 1)).round();
    final pace = '${paceSeconds ~/ 60}:${(paceSeconds % 60).toString().padLeft(2, '0')}';
    final elevation = (sample.elevationM * (useMiles ? 3.28084 : 1)).round();
    final metrics = [
      (
        PhosphorIcons.path,
        'DISTANCE',
        RunFormatUtils.formatDistance(sample.distanceM, useMiles),
        distanceUnit,
        colors.accent,
      ),
      (PhosphorIcons.gauge, 'LIVE PACE', pace, '/$distanceUnit', colors.accent),
      (
        PhosphorIcons.timer,
        'TIME',
        RunFormatUtils.formatDuration(sample.elapsedS),
        '',
        colors.textPrimary,
      ),
      (
        PhosphorIcons.mountains,
        'ELEVATION',
        '$elevation',
        useMiles ? 'FT' : 'M',
        colors.accent,
      ),
    ];

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.48),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border.withValues(alpha: 0.35)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
                letterSpacing: 0.4,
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
            fontFeatures: const [FontFeature.tabularFigures()],
            color: accent,
          ),
        ),
      ),
    ],
  );
}
