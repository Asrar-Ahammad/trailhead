import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';

import '../../../../shared/theme/app_colors.dart';
import 'flyover_3d_map_view.dart';

/// Floating re-center button and map style selector rendered outside the video export boundary.
class FlyoverMapControls extends StatefulWidget {
  const FlyoverMapControls({
    super.key,
    required this.selectedStyle,
    required this.onStyleChanged,
    required this.isFollowing,
    required this.onRecenter,
  });

  final FlyoverMapStyle selectedStyle;
  final ValueChanged<FlyoverMapStyle> onStyleChanged;
  final bool isFollowing;
  final VoidCallback onRecenter;

  @override
  State<FlyoverMapControls> createState() => _FlyoverMapControlsState();
}

class _FlyoverMapControlsState extends State<FlyoverMapControls> {
  bool _showStylePicker = false;

  @override
  Widget build(BuildContext context) {
    final retroColors = Theme.of(context).extension<AppColors>()!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!widget.isFollowing) ...[
          FloatingActionButton.small(
            heroTag: 'flyover_recenter_btn',
            backgroundColor: retroColors.surfaceRaised,
            foregroundColor: retroColors.accent,
            elevation: 0,
            onPressed: widget.onRecenter,
            child: const Icon(PhosphorIcons.crosshair, size: 20),
          ),
          const SizedBox(height: 8),
        ],
        if (_showStylePicker) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
              child: Container(
                decoration: BoxDecoration(
                  color: retroColors.surface.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: retroColors.border.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: FlyoverMapStyle.values.map((style) {
                    final isSelected = style == widget.selectedStyle;
                    return GestureDetector(
                      onTap: () {
                        setState(() => _showStylePicker = false);
                        widget.onStyleChanged(style);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? retroColors.accent.withValues(alpha: 0.18)
                              : Colors.transparent,
                          border: style != FlyoverMapStyle.values.last
                              ? Border(
                                  bottom: BorderSide(
                                    color: retroColors.border.withValues(
                                      alpha: 0.3,
                                    ),
                                    width: 0.5,
                                  ),
                                )
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              style.icon,
                              size: 14,
                              color: isSelected
                                  ? retroColors.accent
                                  : retroColors.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              style.label,
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: isSelected
                                    ? retroColors.textPrimary
                                    : retroColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        GestureDetector(
          onTap: () => setState(() => _showStylePicker = !_showStylePicker),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: retroColors.surface.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: retroColors.border.withValues(alpha: 0.4),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.selectedStyle.icon,
                      size: 14,
                      color: retroColors.accent,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      widget.selectedStyle.label,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.5,
                        color: retroColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _showStylePicker
                          ? PhosphorIcons.caretDown
                          : PhosphorIcons.caretUp,
                      size: 11,
                      color: retroColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
