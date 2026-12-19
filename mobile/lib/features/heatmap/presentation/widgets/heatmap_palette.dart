import 'package:flutter/material.dart';

/// High-contrast multi-color frequency ramp for activity heat map routes:
/// electric blue (1 run) -> vivid cyan (2-3) -> amber (4-6) -> blazing red (7+).
abstract final class HeatmapPalette {
  static const List<Color> tiers = [
    Color(0xFF38BDF8), // Bright sky blue — 1 run
    Color(0xFF22D3EE), // Vivid cyan — 2-3 runs
    Color(0xFFFBBF24), // Bright amber — 4-6 runs
    Color(0xFFFF4D4D), // Blazing red — 7+ runs
  ];

  static Color forLevel(int level) {
    final idx = level.clamp(0, tiers.length - 1);
    return tiers[idx];
  }

  static double strokeWidthForLevel(int level) {
    switch (level) {
      case 0:
        return 3.6;
      case 1:
        return 4.2;
      case 2:
        return 4.8;
      default:
        return 5.4;
    }
  }

  static double opacityForLevel(int level) {
    switch (level) {
      case 0:
        return 0.92;
      case 1:
        return 0.95;
      case 2:
        return 0.98;
      default:
        return 1.0;
    }
  }
}
