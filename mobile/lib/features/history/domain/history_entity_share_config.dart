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

enum ShareMapTheme {
  dark('Dark'),
  light('Light'),
  satellite('Satellite');

  const ShareMapTheme(this.label);

  final String label;
}

/// Palette presets for [ShareActivityScreen].
abstract final class ShareCanvasPresets {
  static const List<({Color color, String label})> routePalette = [
    (color: Color(0xFFFF5A3C), label: 'Trailhead Orange'),
    (color: Color(0xFF4CD97B), label: 'Trail Green'),
    (color: Color(0xFF00E5FF), label: 'Cyber Cyan'),
    (color: Color(0xFFF2B84B), label: 'Warm Amber'),
    (color: Color(0xFFFFFFFF), label: 'Crisp White'),
    (color: Color(0xFFFF5252), label: 'Coral Red'),
  ];
}
