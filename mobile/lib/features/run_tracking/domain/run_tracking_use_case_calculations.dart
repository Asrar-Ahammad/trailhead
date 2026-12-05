import 'dart:math';

class TrackingCalcs {
  static const minimumGpsDistanceM = 4.0;
  static const minimumPaceDistanceM = 20.0;
  static const maxTrackingAccuracyM = 30.0;

  static bool hasMeasuredDistance(double distanceM) =>
      distanceM.isFinite && distanceM >= minimumGpsDistanceM;

  static bool canCalculatePace(double distanceM) =>
      distanceM.isFinite && distanceM >= minimumPaceDistanceM;

  static bool usableGpsAccuracy(double accuracyM) =>
      accuracyM.isFinite && accuracyM > 0 && accuracyM <= maxTrackingAccuracyM;

  /// A fix must move beyond the uncertainty of both readings. Rejected
  /// fixes leave the previous anchor in place so slow walks can accumulate.
  static bool confirmsMovement({
    required double distanceM,
    required double elapsedSeconds,
    required double previousAccuracyM,
    required double accuracyM,
  }) =>
      hasMeasuredDistance(distanceM) &&
      elapsedSeconds > 0 &&
      usableGpsAccuracy(previousAccuracyM) &&
      usableGpsAccuracy(accuracyM) &&
      distanceM >= sqrt(
        previousAccuracyM * previousAccuracyM + accuracyM * accuracyM,
      ) &&
      !isGpsJump(distanceM, elapsedSeconds, accuracyM);

  /// Once movement is underway, accept finer-grained GPS points (4 m, or 2.5 m
  /// on turns >= 20 degrees) when accuracy is good (<= 18 m). Under noisier
  /// fixes (18–30 m), scale the minimum distance with accuracy to limit drift.
  static bool confirmsRoutePoint({
    required double distanceM,
    required double elapsedSeconds,
    required double accuracyM,
    double? bearingChangeDeg,
  }) {
    if (elapsedSeconds <= 0 || !usableGpsAccuracy(accuracyM)) return false;
    if (isGpsJump(distanceM, elapsedSeconds, accuracyM)) return false;
    final baseMin =
        (bearingChangeDeg != null && bearingChangeDeg.abs() >= 20.0)
        ? 2.5
        : minimumGpsDistanceM;
    final minDistance = accuracyM > 18.0
        ? max(baseMin, accuracyM * 0.6)
        : baseMin;
    return distanceM.isFinite && distanceM >= minDistance;
  }

  /// Computes the bearing in degrees (0..360) between two coordinates.
  static double calculateBearing(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    final phi1 = lat1 * pi / 180.0;
    final phi2 = lat2 * pi / 180.0;
    final dLambda = (lon2 - lon1) * pi / 180.0;
    final y = sin(dLambda) * cos(phi2);
    final x = cos(phi1) * sin(phi2) - sin(phi1) * cos(phi2) * cos(dLambda);
    return (atan2(y, x) * 180.0 / pi + 360.0) % 360.0;
  }

  /// Smallest signed angle difference in degrees (-180..180) between bearings.
  static double bearingDelta(double bearingA, double bearingB) {
    final diff = (bearingB - bearingA + 540.0) % 360.0 - 180.0;
    return diff;
  }

  /// Computes the distance between two points in meters using the Haversine formula.
  static double calculateDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const r = 6371000.0; // Earth radius in meters
    final dLat = (lat2 - lat1) * pi / 180.0;
    final dLon = (lon2 - lon1) * pi / 180.0;
    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180.0) *
            cos(lat2 * pi / 180.0) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return r * c;
  }

  /// Filters GPS jumps and poor accuracy coordinates.
  /// Rejects if accuracy is above [maxAccuracy] (default 30m) or if calculated velocity exceeds 12 m/s (~43 km/h).
  static bool isGpsJump(
    double deltaDist,
    double deltaTimeS,
    double accuracy, {
    double maxAccuracy = 30.0,
  }) {
    if (accuracy > maxAccuracy) return true;
    if (deltaTimeS <= 0.0) return false;
    final speed = deltaDist / deltaTimeS;
    if (speed > 12.0) return true;
    return false;
  }

  /// Estimates energy expenditure (calories in Kcal) using MET tables.
  /// Returns null without weight, duration, or measured travel.
  static double? estimateCalories({
    required double? weightKg,
    required double distanceM,
    required int durationS,
  }) {
    if (weightKg == null || !weightKg.isFinite || weightKg <= 0 ||
        durationS <= 0 || !hasMeasuredDistance(distanceM)) {
      return null;
    }
    final met = switch (distanceM / durationS) {
      < 1.38 => 3.5, // Walk
      < 2.22 => 7.0, // Jog
      < 3.33 => 10.0, // Run
      _ => 12.5, // Fast run
    };
    return met * weightKg * (durationS / 3600.0);
  }
}
