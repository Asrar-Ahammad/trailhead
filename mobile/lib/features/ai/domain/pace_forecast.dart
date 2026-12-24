import 'dart:math' as math;
import '../../run_tracking/data/models/run_isar.dart';
import 'activity_evidence.dart';

class PaceForecastResult {
  const PaceForecastResult({
    required this.isAvailable,
    this.reason,
    this.secondsPerKm,
    this.lowSecondsPerKm,
    this.highSecondsPerKm,
    required this.sampleCount,
    this.validationErrorSeconds,
    this.baselineErrorSeconds,
    required this.methodVersion,
    this.validationCount = 0,
    this.targetDistanceMeters,
    this.activityType,
  });

  final bool isAvailable;
  final String? reason;
  final double? secondsPerKm;
  final int? lowSecondsPerKm;
  final int? highSecondsPerKm;
  final int sampleCount;
  final double? validationErrorSeconds;
  final double? baselineErrorSeconds;
  final String methodVersion;
  final int validationCount;
  final double? targetDistanceMeters;
  final String? activityType;
}

/// On-demand rolling-origin validation. No raw locations or cloud inference.
class PaceForecast {
  static const version = 'pace-median-ema-v1';
  static const insufficient =
      'More activity history is needed to generate this prediction.';
  static double _median(List<double> values) {
    final sorted = values.toList()..sort();
    final middle = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[middle]
        : (sorted[middle] + sorted[middle - 1]) / 2;
  }

  static double _estimate(List<double> train) {
    final median = _median(train);
    final mad = _median(train.map((v) => (v - median).abs()).toList());
    final width = math.max(10.0, mad * 4);
    var prediction = median;
    for (final value in train) {
      prediction =
          prediction * 0.55 +
          value.clamp(median - width, median + width) * 0.45;
    }
    return prediction;
  }

  static PaceForecastResult evaluate(List<RunIsar> newestFirst) {
    if (newestFirst.isEmpty) {
      return const PaceForecastResult(
        isAvailable: false,
        reason: insufficient,
        sampleCount: 0,
        methodVersion: version,
      );
    }
    final latest = newestFirst.first;
    final d = latest.distanceM;
    if (d == null || d < 500 || latest.startTime == null) {
      return const PaceForecastResult(
        isAvailable: false,
        reason: insufficient,
        sampleCount: 0,
        methodVersion: version,
      );
    }
    final dates = <String>{};
    final samples = <double>[];
    for (final r in newestFirst) {
      if (r.startTime == null ||
          !ActivityEvidence.valid(r) ||
          r.activityType != latest.activityType ||
          (r.distanceM! / d - 1).abs() > 0.2) {
        continue;
      }
      final age = latest.startTime!.difference(r.startTime!);
      if (age.isNegative || age.inDays > 180) continue;
      final pace = r.durationS! * 1000 / r.distanceM!;
      if (pace < 120 ||
          pace > 1800 ||
          !dates.add(r.startTime!.toLocal().toIso8601String().substring(0, 10))) {
        continue;
      }
      samples.add(pace);
      if (samples.length == 40) break;
    }
    if (samples.length < 14) {
      return PaceForecastResult(
        isAvailable: false,
        reason: insufficient,
        sampleCount: samples.length,
        methodVersion: version,
        targetDistanceMeters: d,
        activityType: latest.activityType,
      );
    }
    final values = samples.reversed.toList();
    final errors = <double>[];
    double baseline = 0;
    for (int i = 8; i < values.length; i++) {
      final train = values.sublist(0, i);
      errors.add((_estimate(train) - values[i]).abs());
      baseline += (_median(train) - values[i]).abs();
    }
    final total = errors.fold<double>(0, (a, b) => a + b);
    final meanError = total / errors.length;
    final baselineError = baseline / errors.length;
    if (total >= baseline || meanError > _median(values) * 0.2) {
      return PaceForecastResult(
        isAvailable: false,
        reason: insufficient,
        sampleCount: samples.length,
        validationErrorSeconds: meanError,
        baselineErrorSeconds: baselineError,
        methodVersion: version,
        validationCount: errors.length,
        targetDistanceMeters: d,
        activityType: latest.activityType,
      );
    }
    errors.sort();
    final width = math.max(10, errors[(errors.length * .8).floor()].ceil());
    final center = _estimate(values);
    final low = math.max(0, ((center - width) / 5).floor() * 5);
    final high = ((center + width) / 5).ceil() * 5;
    return PaceForecastResult(
      isAvailable: true,
      secondsPerKm: center,
      lowSecondsPerKm: low,
      highSecondsPerKm: high,
      sampleCount: samples.length,
      validationErrorSeconds: meanError,
      baselineErrorSeconds: baselineError,
      methodVersion: version,
      validationCount: errors.length,
      targetDistanceMeters: d,
      activityType: latest.activityType,
    );
  }

  static String forecast(List<RunIsar> newestFirst) {
    final result = evaluate(newestFirst);
    if (!result.isAvailable) return insufficient;
    return 'Next comparable ${result.activityType == "walk" ? "walk" : "run"} · ${ActivityEvidence.clock(result.lowSecondsPerKm!)}–${ActivityEvidence.clock(result.highSecondsPerKm!)}/km.\nBased on ${result.sampleCount} different days within 20% of ${(result.targetDistanceMeters! / 1000).toStringAsFixed(2)} km. The range uses recent validation errors, not a guarantee.\n${result.validationCount} past predictions · mean error ${result.validationErrorSeconds!.round()} s/km vs ${result.baselineErrorSeconds!.round()} for the historical median.';
  }
}
