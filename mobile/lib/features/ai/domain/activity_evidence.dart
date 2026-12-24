import 'dart:convert';
import 'dart:math' as math;
import '../../run_tracking/domain/run_tracking_use_case_calculations.dart';
import '../../run_tracking/data/models/run_isar.dart';

/// Canonical measurements only. No coordinates, titles or free-form notes.
class ActivityEvidence {
  final Map<String, Object> values;
  final List<String> facts;
  ActivityEvidence._(this.values, this.facts);
  bool? get isNegativeSplit => values['isNegativeSplit'] as bool?;
  bool? get isPositiveSplit => values['isPositiveSplit'] as bool?;
  double? get paceVariabilityCv => values['paceVariabilityCv'] as double?;
  String get context =>
      jsonEncode({'schema': 1, 'activity': values, 'facts': facts});
  String get summary => facts.join('\n');
  static String clock(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds ~/ 60 % 60).toString().padLeft(2, '0');
    final rest = (seconds % 60).toString().padLeft(2, '0');
    return hours > 0 ? '$hours:$minutes:$rest' : '$minutes:$rest';
  }

  static bool valid(RunIsar r) =>
      r.status == 'completed' &&
      TrackingCalcs.canCalculatePace(r.distanceM ?? 0) &&
      r.distanceM!.isFinite &&
      (r.durationS ?? 0) > 0 &&
      (r.durationS! * 1000 / r.distanceM!).isFinite;
  static ActivityEvidence? build(
    RunIsar r,
    Iterable<RunIsar> previous, {
    List<double>? splitSecondsPerKm,
  }) {
    if (!valid(r)) return null;
    final m = r.distanceM!, seconds = r.durationS!;
    final type = r.activityType == 'walk' ? 'walk' : 'run';
    final pace = seconds * 1000 / m;
    final data = <String, Object>{
      'type': type,
      'metres': m,
      'recordedSeconds': seconds,
      'secondsPerKm': pace,
      'metresPerSecond': m / seconds,
    };
    final facts = [
      '${type == 'walk' ? 'Walk' : 'Run'} · ${(m / 1000).toStringAsFixed(2)} km in ${clock(seconds)}',
      'Average pace · ${clock(pace.round())}/km',
    ];
    final start = r.startTime;
    if (start != null && r.endTime != null) {
      final elapsed = r.endTime!.difference(start).inSeconds;
      if (elapsed >= seconds) data['elapsedSeconds'] = elapsed;
    }
    if ((r.stepCount ?? 0) > 0) {
      data['steps'] = r.stepCount!;
      data['estimatedMetresPerStep'] = m / r.stepCount!;
      facts.add('${r.stepCount} recorded steps');
    }
    if ((r.avgCadenceSpm ?? 0) > 0 && r.avgCadenceSpm!.isFinite) {
      data['stepsPerMinute'] = r.avgCadenceSpm!;
      facts.add('Cadence · ${r.avgCadenceSpm!.round()} steps/min');
    }
    if ((r.elevationGainM ?? 0) > 0 && r.elevationGainM!.isFinite) {
      data['gainMetres'] = r.elevationGainM!;
      facts.add('Elevation gain · ${r.elevationGainM!.round()} m');
    }
    if (start != null) {
      final seen = <String>{if (r.clientRunId != null) r.clientRunId!};
      double metres = 0, rolling = 0, month = 0;
      int duration = 0, count = 0;
      for (final p in previous) {
        final t = p.startTime;
        if (!valid(p) ||
            t == null ||
            !t.isBefore(start) ||
            (p.activityType ?? 'run') != type ||
            !seen.add(p.clientRunId ?? 'id:${p.id}')) {
          continue;
        }
        final age = start.difference(t);
        if (age > const Duration(days: 28)) continue;
        month += p.distanceM!;
        if (age <= const Duration(days: 7)) rolling += p.distanceM!;
        if ((p.distanceM! / m - 1).abs() > 0.2) continue;
        metres += p.distanceM!;
        duration += p.durationS!;
        count++;
      }
      if (month.isFinite) {
        data['prior7dMetres'] = rolling;
        data['prior28dMetres'] = month;
      }
      if (count > 0 && metres.isFinite && (duration * 1000 / metres).isFinite) {
        final reference = duration * 1000 / metres;
        data['comparableCount'] = count;
        data['referenceSecondsPerKm'] = reference;
        final difference = (pace - reference).round();
        final comparison = difference == 0
            ? 'Matched pace'
            : '${difference.abs()} s/km ${difference < 0 ? 'faster' : 'slower'}';
        facts.add(
          '$comparison vs $count similar ${count == 1 ? type : '${type}s'} over the prior 28 days.',
        );
      }
    }
    if (splitSecondsPerKm != null) {
      final validSplits = [
        for (final s in splitSecondsPerKm)
          if (s.isFinite && s > 0) s,
      ];
      if (validSplits.length >= 2) {
        final half = validSplits.length ~/ 2;
        final firstHalf =
            validSplits.sublist(0, half).reduce((a, b) => a + b) / half;
        final secondHalf =
            validSplits
                .sublist(validSplits.length - half)
                .reduce((a, b) => a + b) /
            half;
        final isNegative = secondHalf < firstHalf;
        final isPositive = secondHalf > firstHalf;
        data['isNegativeSplit'] = isNegative;
        data['isPositiveSplit'] = isPositive;

        final mean = validSplits.reduce((a, b) => a + b) / validSplits.length;
        final variance =
            validSplits
                .map((s) => (s - mean) * (s - mean))
                .reduce((a, b) => a + b) /
            validSplits.length;
        final cv = mean > 0 ? math.sqrt(variance) / mean : double.nan;
        if (cv.isFinite && !cv.isNaN) {
          data['paceVariabilityCv'] = cv;
        }

        if (isNegative) {
          facts.add('Negative split · finished faster than the opening half.');
        } else if (isPositive) {
          facts.add('Positive split · opening half was faster than the finish.');
        }
      }
    }
    return ActivityEvidence._(data, facts);
  }

  // The model selects evidence and a reflection. Only verified facts are rendered.
  String? validated(String raw) {
    try {
      final value = jsonDecode(raw.trim());
      if (value is! Map || value.length != 2) return null;
      final index = value['highlight'];
      final next = value['reflection'];
      if (index is! int ||
          index < 1 ||
          index >= facts.length ||
          next is! int ||
          next < 0 ||
          next >= reflections.length) {
        return null;
      }
      return [
        facts.first,
        facts[index],
        for (int i = 1; i < facts.length; i++)
          if (i != index) facts[i],
        reflections[next],
      ].join('\n');
    } on FormatException {
      return null;
    }
  }

  static const reflections = [
    'How did this pace feel?',
    'What helped you stay comfortable today?',
    'What would you change on a similar route?',
  ];
}
