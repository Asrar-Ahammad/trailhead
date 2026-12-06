import 'package:flutter/material.dart';

enum ShareAspectRatio {
  square(1.0, '1:1'),
  story(9.0 / 16.0, '9:16');

  const ShareAspectRatio(this.ratio, this.label);

  final double ratio;
  final String label;
}

enum ShareCardBackground {
  dark('Dark'),
  light('Light'),
  none('Transparent');

  const ShareCardBackground(this.label);

  final String label;
}

/// Palette presets for [ShareActivityScreen].
abstract final class ShareCanvasPresets {
  static const List<Color> routePalette = [
    Color(0xFFFF5A3C), // Trailhead Accent
    Color(0xFF4CD97B), // Trail Green
    Color(0xFF00E5FF), // Cyber Cyan
    Color(0xFFF2B84B), // Warm Amber
    Color(0xFFFFFFFF), // Crisp White
    Color(0xFFFF5252), // Coral Red
  ];
}
