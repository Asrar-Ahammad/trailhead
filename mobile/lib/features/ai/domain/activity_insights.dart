import 'dart:math' as math;

import '../../run_tracking/data/models/run_isar.dart';
import 'activity_evidence.dart';

/// Pure-Dart proactive insight generated from local activity history.
class ProactiveInsight {
  const ProactiveInsight({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.sampleSize,
    required this.confidence,
    required this.evidenceActivityIds,
    required this.generatedAt,
    this.expiresAt,
    this.dismissed = false,
  });

  final String id;
  final String type;
  final String title;
  final String description;
  final int sampleSize;
  final double confidence;
  final List<String> evidenceActivityIds;
  final DateTime generatedAt;
  final DateTime? expiresAt;
  final bool dismissed;

  ProactiveInsight copyWith({bool? dismissed}) => ProactiveInsight(
    id: id,
    type: type,
    title: title,
    description: description,
    sampleSize: sampleSize,
    confidence: confidence,
    evidenceActivityIds: evidenceActivityIds,
    generatedAt: generatedAt,
    expiresAt: expiresAt,
    dismissed: dismissed ?? this.dismissed,
  );
}

/// Local, deterministic analytics engine for activity patterns and anomalies.
class ActivityInsightEngine {
  const ActivityInsightEngine._();

  static String _activityId(RunIsar r) => r.clientRunId ?? 'id:${r.id}';

  static double _pace(RunIsar r) => r.durationS! * 1000 / r.distanceM!;

  static double _median(List<double> values) {
    final sorted = values.toList()..sort();
    final mid = sorted.length ~/ 2;
    return sorted.length.isOdd
        ? sorted[mid]
        : (sorted[mid] + sorted[mid - 1]) / 2;
  }

  static List<RunIsar> _dedupValid(Iterable<RunIsar> activities) {
    final seen = <String>{};
    final result = <RunIsar>[];
    for (final r in activities) {
      if (!ActivityEvidence.valid(r)) continue;
      if (!seen.add(_activityId(r))) continue;
      result.add(r);
    }
    return result;
  }

  /// Robust MAD-based pace outlier detection. Never throws on empty/small history.
  static List<RunIsar> detectPaceAnomalies(Iterable<RunIsar> activities) {
    final valid = _dedupValid(activities);
    if (valid.length < 4) return const [];

    final paces = valid.map(_pace).toList();
    final median = _median(paces);
    final deviations = paces.map((p) => (p - median).abs()).toList();
    final mad = _median(deviations);
    // Consistency constant for normal distribution with a floor to avoid noise flags.
    final scale = math.max(mad * 1.4826, 15.0);

    final anomalies = <RunIsar>[];
    for (var i = 0; i < valid.length; i++) {
      final score = (paces[i] - median).abs() / scale;
      if (score > 3.5) {
        anomalies.add(valid[i]);
      }
    }
    return anomalies;
  }

  /// Finds similar activities by canonical distance (metres) and activity type.
  static List<RunIsar> findSimilarActivities(
    RunIsar target,
    Iterable<RunIsar> history, {
    int limit = 5,
  }) {
    if (!ActivityEvidence.valid(target) || limit <= 0) return const [];
    final targetId = _activityId(target);
    final targetType = target.activityType ?? 'run';
    final targetDistance = target.distanceM!;

    final candidates = _dedupValid(history)
        .where(
          (r) =>
              _activityId(r) != targetId &&
              (r.activityType ?? 'run') == targetType,
        )
        .toList();

    candidates.sort((a, b) {
      final diffA = (a.distanceM! - targetDistance).abs() / targetDistance;
      final diffB = (b.distanceM! - targetDistance).abs() / targetDistance;
      final byDistance = diffA.compareTo(diffB);
      if (byDistance != 0) return byDistance;
      final timeA = a.startTime;
      final timeB = b.startTime;
      if (timeA == null && timeB == null) return 0;
      if (timeA == null) return 1;
      if (timeB == null) return -1;
      return timeB.compareTo(timeA);
    });

    return candidates.take(limit).toList();
  }

  /// Compares morning (before 12:00) vs evening (17:00+) runs with >= 3 samples each.
  /// States association only and never implies causation.
  static ProactiveInsight? morningVsEveningPattern(
    Iterable<RunIsar> activities, {
    DateTime? generatedAt,
  }) {
    final runs = _dedupValid(activities)
        .where(
          (r) => (r.activityType ?? 'run') == 'run' && r.startTime != null,
        )
        .toList();

    final morning = <RunIsar>[];
    final evening = <RunIsar>[];
    for (final r in runs) {
      final hour = r.startTime!.toLocal().hour;
      if (hour < 12) {
        morning.add(r);
      } else if (hour >= 17) {
        evening.add(r);
      }
    }
    if (morning.length < 3 || evening.length < 3) return null;

    final morningAvg =
        morning.map(_pace).fold<double>(0, (a, b) => a + b) / morning.length;
    final eveningAvg =
        evening.map(_pace).fold<double>(0, (a, b) => a + b) / evening.length;
    final diff = (morningAvg - eveningAvg).abs().round();
    final faster = morningAvg < eveningAvg ? 'morning' : 'evening';
    final sampleSize = morning.length + evening.length;
    final confidence = math.min(0.9, 0.4 + sampleSize * 0.03);
    final now = generatedAt ?? DateTime.now();

    final description = diff == 0
        ? 'Your ${morning.length} morning runs and ${evening.length} evening runs averaged nearly the same pace (${ActivityEvidence.clock(morningAvg.round())}/km). This is an observed pattern and does not imply causation.'
        : 'Across ${morning.length} morning runs (${ActivityEvidence.clock(morningAvg.round())}/km) and ${evening.length} evening runs (${ActivityEvidence.clock(eveningAvg.round())}/km), $faster runs averaged $diff s/km faster. This is an observed pattern and does not imply causation.';

    return ProactiveInsight(
      id: 'pattern:morning_vs_evening:${now.year}-${now.month}-${now.day}',
      type: 'time_of_day_pattern',
      title: 'Morning vs evening pace',
      description: description,
      sampleSize: sampleSize,
      confidence: confidence,
      evidenceActivityIds: [
        ...morning.map(_activityId),
        ...evening.map(_activityId),
      ],
      generatedAt: now,
      expiresAt: now.add(const Duration(days: 7)),
    );
  }

  /// Builds weekly proactive insights with explicit sample sizes and evidence IDs.
  static List<ProactiveInsight> buildWeeklyInsights(
    Iterable<RunIsar> activities, {
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final expiresAt = reference.add(const Duration(days: 7));
    final valid = _dedupValid(activities);
    if (valid.isEmpty) return const [];

    final insights = <ProactiveInsight>[];

    final last7Start = reference.subtract(const Duration(days: 7));
    final recent = valid
        .where(
          (r) =>
              r.startTime != null &&
              !r.startTime!.isBefore(last7Start) &&
              !r.startTime!.isAfter(reference),
        )
        .toList();

    if (recent.isNotEmpty) {
      final totalMetres = recent.fold<double>(
        0,
        (sum, r) => sum + r.distanceM!,
      );
      final totalSeconds = recent.fold<int>(0, (sum, r) => sum + r.durationS!);
      final avgPace = ActivityEvidence.clock(
        (totalSeconds * 1000 / totalMetres).round(),
      );
      insights.add(
        ProactiveInsight(
          id: 'weekly:summary:${reference.year}-${reference.month}-${reference.day}',
          type: 'weekly_summary',
          title: 'Last 7 days overview',
          description:
              '${recent.length} ${recent.length == 1 ? 'activity' : 'activities'} totaling ${(totalMetres / 1000).toStringAsFixed(2)} km at an average pace of $avgPace/km.',
          sampleSize: recent.length,
          confidence: 1.0,
          evidenceActivityIds: recent.map(_activityId).toList(),
          generatedAt: reference,
          expiresAt: expiresAt,
        ),
      );
    }

    final timePattern = morningVsEveningPattern(valid, generatedAt: reference);
    if (timePattern != null) {
      insights.add(timePattern);
    }

    final anomalies = detectPaceAnomalies(valid);
    if (anomalies.isNotEmpty) {
      insights.add(
        ProactiveInsight(
          id: 'weekly:anomalies:${reference.year}-${reference.month}-${reference.day}',
          type: 'pace_anomaly',
          title: 'Unusual pace detected',
          description:
              '${anomalies.length} ${anomalies.length == 1 ? 'activity' : 'activities'} stood out from your typical pace across ${valid.length} recorded activities.',
          sampleSize: valid.length,
          confidence: math.min(0.9, 0.5 + valid.length * 0.02),
          evidenceActivityIds: anomalies.map(_activityId).toList(),
          generatedAt: reference,
          expiresAt: expiresAt,
        ),
      );
    }

    return insights;
  }
}
