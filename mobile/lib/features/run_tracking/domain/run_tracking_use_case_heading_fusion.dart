import 'dart:math' as math;

import 'run_tracking_entity_heading.dart';

/// Pure sensor-fusion and shortest-angle smoothing logic for live user heading.
abstract final class HeadingFusion {
  static const double gpsSpeedThresholdMps = 1.5;

  /// Normalizes any angle in degrees to `[0, 360)`.
  static double normalizeDegrees(double degrees) =>
      ((degrees % 360.0) + 360.0) % 360.0;

  /// Shortest signed angular delta in degrees `[-180, 180]` from [fromDeg] to [toDeg].
  static double shortestAngleDelta(double fromDeg, double toDeg) {
    var diff = (toDeg - fromDeg) % 360.0;
    if (diff > 180.0) diff -= 360.0;
    if (diff < -180.0) diff += 360.0;
    return diff;
  }

  /// Low-pass filters [targetDeg] from [currentDeg] along the shortest arc.
  static double smoothDegrees(
    double currentDeg,
    double targetDeg, {
    double alpha = 0.28,
  }) {
    final delta = shortestAngleDelta(currentDeg, targetDeg);
    return normalizeDegrees(currentDeg + delta * alpha);
  }

  /// Selects GPS course heading when moving (`speed > 1.5 m/s`), otherwise compass heading.
  static HeadingData? fuse({
    required double? compassHeading,
    required double? compassAccuracy,
    required double? gpsHeading,
    required double? gpsSpeedMps,
  }) {
    if (gpsSpeedMps != null &&
        gpsSpeedMps > gpsSpeedThresholdMps &&
        gpsHeading != null &&
        gpsHeading.isFinite &&
        gpsHeading >= 0) {
      return HeadingData(
        headingDegrees: normalizeDegrees(gpsHeading),
        isGpsHeading: true,
      );
    }

    if (compassHeading != null && compassHeading.isFinite) {
      return HeadingData(
        headingDegrees: normalizeDegrees(compassHeading),
        accuracyDegrees: (compassAccuracy != null && compassAccuracy.isFinite)
            ? compassAccuracy
            : null,
        isGpsHeading: false,
      );
    }

    if (gpsHeading != null && gpsHeading.isFinite && gpsHeading >= 0) {
      return HeadingData(
        headingDegrees: normalizeDegrees(gpsHeading),
        isGpsHeading: true,
      );
    }

    return null;
  }

  /// Maps heading accuracy to a directional cone half-angle in radians.
  /// Wider cone when compass accuracy is low; narrower when confident or GPS-driven.
  static double coneHalfAngleRadians({
    double? accuracyDegrees,
    bool isGpsHeading = false,
  }) {
    if (isGpsHeading || accuracyDegrees == null) {
      return 0.40; // ~46° total
    }
    final clamped = accuracyDegrees.clamp(5.0, 50.0);
    // 5° accuracy -> ~0.35 rad (~40°); 50° accuracy -> ~0.75 rad (~86°)
    return 0.35 + ((clamped - 5.0) / 45.0) * 0.40 * (math.pi / math.pi);
  }
}
