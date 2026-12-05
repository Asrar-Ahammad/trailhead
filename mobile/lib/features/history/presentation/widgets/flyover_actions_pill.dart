import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';

/// Frosted-glass pill housing telemetry HUD toggle and share actions on the flyover screen.
class FlyoverActionsPill extends StatelessWidget {
  const FlyoverActionsPill({
    super.key,
    required this.colors,
    required this.telemetryVisible,
    required this.onToggleTelemetry,
    required this.onShare,
  });

  final AppColors colors;
  final bool telemetryVisible;
  final VoidCallback onToggleTelemetry;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: colors.border.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                button: true,
                toggled: telemetryVisible,
                label: telemetryVisible
                    ? 'Hide telemetry HUD'
                    : 'Show telemetry HUD',
                child: Tooltip(
                  message: telemetryVisible
                      ? 'Hide telemetry HUD'
                      : 'Show telemetry HUD',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(999),
                      ),
                      onTap: onToggleTelemetry,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 10,
                        ),
                        child: Icon(
                          telemetryVisible
                              ? PhosphorIcons.chartBarFill
                              : PhosphorIcons.chartBar,
                          color: telemetryVisible
                              ? colors.accent
                              : colors.textSecondary,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 20,
                color: colors.border.withValues(alpha: 0.35),
              ),
              Semantics(
                button: true,
                label: 'Share flyover video',
                child: Tooltip(
                  message: 'Share flyover video',
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(999),
                      ),
                      onTap: onShare,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 10,
                        ),
                        child: Icon(
                          PhosphorIcons.shareNetwork,
                          color: colors.accent,
                          size: 20,
                        ),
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
