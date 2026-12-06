import 'predictions_entity_race_predictions.dart';
import '../../run_tracking/domain/run_tracking_use_case_format_activity.dart';

String formatRaceEstimate(RaceEstimate estimate) {
  if (estimate.distanceMeters <= 400) {
    return '${estimate.seconds.toStringAsFixed(2)}s';
  }
  final formatted = RunFormatUtils.formatDuration(estimate.seconds.round());
  return formatted.startsWith('0') ? formatted.substring(1) : formatted;
}

/// Formats the target pace for [estimate] as "M:SS /km" (or "/mi").
String formatRacePace(RaceEstimate estimate, {bool useMiles = false}) {
  if (estimate.distanceMeters <= 0 || estimate.seconds <= 0) {
    return '-:--';
  }
  final secondsPerKm = estimate.seconds / (estimate.distanceMeters / 1000.0);
  final pace = RunFormatUtils.formatPaceSeconds(
    secondsPerKm,
    useMiles: useMiles,
  );
  final unit = RunFormatUtils.getUnitString(useMiles);
  return '$pace /$unit';
}

/// Formats [estimate.distanceMeters] cleanly for display in the hero summary.
String formatRaceDistance(RaceEstimate estimate, {bool useMiles = false}) {
  if (estimate.distanceMeters < 1000) {
    return '${estimate.distanceMeters.round()} m';
  }
  final value = RunFormatUtils.distanceInUnit(estimate.distanceMeters, useMiles);
  final unit = RunFormatUtils.getUnitString(useMiles);
  final formatted = value % 1 == 0
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  return '$formatted $unit';
}
