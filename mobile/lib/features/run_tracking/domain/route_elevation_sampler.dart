/// Samples altitude at the first fix and every 200 metres of recorded travel.
class RouteElevationSampler {
  static const intervalMeters = 200.0;
  double? _lastDistance;
  double? _lastAltitude;
  double gain = 0;

  double? sample(double distance, double? altitude) {
    if (altitude == null || !altitude.isFinite) return null;
    final previousDistance = _lastDistance;
    if (previousDistance != null &&
        distance - previousDistance < intervalMeters - 0.001) {
      return null;
    }
    final previousAltitude = _lastAltitude;
    if (previousAltitude != null && altitude > previousAltitude) {
      gain += altitude - previousAltitude;
    }
    _lastDistance = distance;
    _lastAltitude = altitude;
    return altitude;
  }
}
