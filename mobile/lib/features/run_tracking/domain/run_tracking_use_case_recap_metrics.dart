import 'run_tracking_use_case_calculations.dart';

typedef RecapMetrics = ({double? calories, double? cadence, double? stride});

RecapMetrics recapMetrics({
  required double distanceM,
  double? calories,
  double? cadence,
  double? stride,
}) => (
  calories: TrackingCalcs.hasMeasuredDistance(distanceM) ? calories : null,
  cadence: cadence,
  stride: TrackingCalcs.hasMeasuredDistance(distanceM) ? stride : null,
);
