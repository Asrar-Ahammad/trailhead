import 'dart:math';
import '../../run_tracking/domain/route_elevation_sampler.dart';

typedef GapSample = ({
  double? lat,
  double? lng,
  double? elevation,
  DateTime? timestamp,
  bool isPaused,
});

abstract final class GapCalculator {
  static const double _earthRadius = 6371e3;
  static const double _flatCost = 3.6;

  static double _haversine(double lat1, double lon1, double lat2, double lon2) {
    final phi1 = lat1 * pi / 180;
    final phi2 = lat2 * pi / 180;
    final deltaPhi = (lat2 - lat1) * pi / 180;
    final deltaLambda = (lon2 - lon1) * pi / 180;

    final a =
        sin(deltaPhi / 2) * sin(deltaPhi / 2) +
        cos(phi1) * cos(phi2) * sin(deltaLambda / 2) * sin(deltaLambda / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return _earthRadius * c;
  }

  static double _gradeCostFactor(double gradeDecimal) {
    final i = gradeDecimal;
    final i2 = i * i;
    final i3 = i2 * i;
    final i4 = i3 * i;
    final i5 = i4 * i;

    final cost =
        155.4 * i5 - 30.4 * i4 - 43.3 * i3 + 46.3 * i2 + 19.5 * i + _flatCost;
    return cost / _flatCost;
  }

  static double? computeGap(Iterable<GapSample> rawPoints) {
    GapSample? previous;
    double distance = 0;
    double elapsed = 0;
    double? lastElevation;
    double sampleDistance = 0;
    double sampleElapsed = 0;
    double weightedPace = 0;
    double measuredDistance = 0;

    for (final point in rawPoints) {
      if (point.lat == null || point.lng == null || point.timestamp == null) {
        continue;
      }
      final prior = previous;
      if (prior != null) {
        final seconds = point.timestamp!.difference(prior.timestamp!).inMilliseconds / 1000;
        if (seconds <= 0) continue;
        if (!point.isPaused && !prior.isPaused) {
          distance += _haversine(prior.lat!, prior.lng!, point.lat!, point.lng!);
          elapsed += seconds;
        }
      }
      previous = point;
      if (point.isPaused) continue;
      final altitude = point.elevation;
      if (altitude == null || !altitude.isFinite) continue;
      final base = lastElevation;
      final segment = distance - sampleDistance;
      if (base != null && segment < RouteElevationSampler.intervalMeters - 0.001) {
        continue;
      }
      if (base != null) {
        final grade = (altitude - base) / segment;
        if (grade.abs() <= 0.40) {
          weightedPace += (elapsed - sampleElapsed) * 1000 / _gradeCostFactor(grade);
          measuredDistance += segment;
        }
      }
      lastElevation = altitude;
      sampleDistance = distance;
      sampleElapsed = elapsed;
    }
    return measuredDistance > 0 ? weightedPace / measuredDistance : null;
  }
}