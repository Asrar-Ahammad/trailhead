import '../../stats/domain/stats_use_case_grade_adjusted_pace.dart';
import 'history_use_case_route_analytics.dart';

typedef ActivityBiometrics = ({double? pace, double? elevation, int? steps});

ActivityBiometrics activityBiometrics({
  required double? storedPace,
  required double? storedElevation,
  required int? steps,
  required double? cadence,
  required int? duration,
  required List<GapSample> route,
}) => (
  pace: (storedPace ?? 0) > 0 ? storedPace : GapCalculator.computeGap(route),
  elevation: route.any((point) => point.elevation != null)
      ? analyzeRoute(
          route.map<RouteMetricPoint>((point) => (
            lat: point.lat,
            lng: point.lng,
            timestamp: point.timestamp,
            elevation: point.elevation,
            isPaused: point.isPaused,
            speed: null,
            cadence: null,
          )).toList(),
          storedElevation: storedElevation,
        ).elevationGain
      : storedElevation,
  steps:
      (steps != null && steps > 0)
          ? steps
          : ((cadence ?? 0) > 0 && (duration ?? 0) > 0
                ? (cadence! * duration! / 60).round()
                : steps),
);
