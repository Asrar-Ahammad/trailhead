import 'dart:math' as math;

import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_point_isar.dart';

/// Candidate personal record computed from local run data.
class ComputedBestEffort {
  const ComputedBestEffort({
    required this.category,
    required this.value,
    required this.achievedAt,
    required this.rank,
    required this.runId,
  });

  final String category;
  final double value;
  final DateTime achievedAt;
  final int rank;
  final String runId;
}

/// Standard distance benchmark targets in meters.
const Map<String, double> bestEffortDistanceTargetsM = {
  '100m': 100.0,
  '400m': 400.0,
  '1k': 1000.0,
  '1 mile': 1609.344,
  '5k': 5000.0,
  '10k': 10000.0,
  'half': 21097.5,
  'marathon': 42195.0,
};

const double _minRealisticPaceSPerKm = 105.0; // 1:45 /km upper-speed guard
const int _maxRanksPerCategory = 3;

/// Computes top-[_maxRanksPerCategory] best-effort records across all completed
/// runs and their GPS route points.
List<ComputedBestEffort> computeAllBestEfforts({
  required Iterable<RunIsar> runs,
  required Map<String, List<RunPointIsar>> pointsByRunId,
}) {
  final candidates = <ComputedBestEffort>[];

  void addCandidate(String category, double value, DateTime date, String runId) {
    candidates.add(
      ComputedBestEffort(
        category: category,
        value: value,
        achievedAt: date,
        rank: 1,
        runId: runId,
      ),
    );
  }

  for (final run in runs) {
    if (run.status != 'completed') continue;
    final runId = run.clientRunId;
    if (runId == null || runId.isEmpty) continue;
    final achievedAt = run.startTime ?? run.endTime;
    if (achievedAt == null) continue;

    final dist = run.distanceM ?? 0;
    final dur = run.durationS ?? 0;
    final rawPoints = pointsByRunId[runId] ?? const <RunPointIsar>[];
    final pointElevs = rawPoints
        .where((p) => !p.isPaused)
        .map((p) => p.elevation)
        .whereType<double>()
        .where((e) => e.isFinite);
    final maxElev = pointElevs.isNotEmpty
        ? pointElevs.reduce(math.max)
        : (run.elevationGainM ?? 0);

    if (dist > 0) {
      addCandidate('longest_run', dist, achievedAt, runId);
    }
    if (dur > 0) {
      addCandidate('longest_duration', dur.toDouble(), achievedAt, runId);
    }
    if (maxElev > 0) {
      addCandidate('max_elevation', maxElev, achievedAt, runId);
    }

    // Distance time benchmarks apply to runs (not walks).
    if (run.activityType == 'walk') continue;

    final track = _buildTrack(rawPoints);

    if (track.length >= 2) {
      for (final entry in bestEffortDistanceTargetsM.entries) {
        final fastestSeconds = _fastestTimeForDistance(track, entry.value);
        if (fastestSeconds != null &&
            _isRealisticTime(fastestSeconds, entry.value)) {
          addCandidate(entry.key, fastestSeconds, achievedAt, runId);
        }
      }
    } else if (dist > 0 && dur > 0) {
      // Fallback for imported/manual runs that lack GPS trackpoints.
      for (final entry in bestEffortDistanceTargetsM.entries) {
        if (dist >= entry.value) {
          final proratedSeconds = dur * (entry.value / dist);
          if (_isRealisticTime(proratedSeconds, entry.value)) {
            addCandidate(entry.key, proratedSeconds, achievedAt, runId);
          }
        }
      }
    }
  }

  return rankBestEfforts(candidates);
}

List<ComputedBestEffort> rankBestEfforts(Iterable<ComputedBestEffort> candidates) {
  final candidatesByCategory = <String, List<ComputedBestEffort>>{};
  for (final item in candidates) {
    candidatesByCategory.putIfAbsent(item.category, () => []).add(item);
  }
  final ranked = <ComputedBestEffort>[];
  for (final entry in candidatesByCategory.entries) {
    final category = entry.key;
    final higherIsBetter = isHigherBetterCategory(category);
    final list = entry.value
      ..sort((a, b) => higherIsBetter
          ? b.value.compareTo(a.value)
          : a.value.compareTo(b.value));

    final limit = math.min(list.length, _maxRanksPerCategory);
    for (var i = 0; i < limit; i++) {
      final item = list[i];
      ranked.add(
        ComputedBestEffort(
          category: item.category,
          value: item.value,
          achievedAt: item.achievedAt,
          rank: i + 1,
          runId: item.runId,
        ),
      );
    }
  }

  return ranked;
}

/// Whether higher numeric values are better for [category]
/// (e.g. `longest_run`, `longest_duration`, `max_elevation`).
bool isHigherBetterCategory(String category) {
  final c = category.toLowerCase();
  return c == 'longest_run' || c == 'longest_duration' || c == 'max_elevation';
}

bool _isRealisticTime(double seconds, double targetMeters) {
  if (!seconds.isFinite || seconds <= 0) return false;
  final paceSPerKm = seconds / (targetMeters / 1000.0);
  return paceSPerKm >= _minRealisticPaceSPerKm;
}

class _TrackSample {
  const _TrackSample(this.cumDistanceM, this.cumSeconds);
  final double cumDistanceM;
  final double cumSeconds;
}

List<_TrackSample> _buildTrack(List<RunPointIsar> rawPoints) {
  final valid = rawPoints
      .where(
        (p) =>
            !p.isPaused &&
            p.lat != null &&
            p.lng != null &&
            p.timestamp != null,
      )
      .toList()
    ..sort((a, b) {
      final seqCmp = a.sequence.compareTo(b.sequence);
      if (seqCmp != 0) return seqCmp;
      return a.timestamp!.compareTo(b.timestamp!);
    });

  if (valid.length < 2) return const [];

  final samples = <_TrackSample>[const _TrackSample(0.0, 0.0)];
  var cumDist = 0.0;
  var cumSec = 0.0;

  for (var i = 1; i < valid.length; i++) {
    final prev = valid[i - 1];
    final curr = valid[i];
    final dt = curr.timestamp!.difference(prev.timestamp!).inMilliseconds / 1000.0;
    if (dt < 0) continue;

    final segDist = _haversineMeters(
      prev.lat!,
      prev.lng!,
      curr.lat!,
      curr.lng!,
    );
    // Ignore obvious GPS jumps (> 12 m/s over > 1s).
    if (dt > 0 && segDist / dt > 12.0) continue;

    cumDist += segDist;
    cumSec += dt;
    samples.add(_TrackSample(cumDist, cumSec));
  }

  return samples;
}

double? _fastestTimeForDistance(List<_TrackSample> track, double targetM) {
  if (track.length < 2 || track.last.cumDistanceM < targetM) return null;

  double? bestTime;
  var left = 0;

  for (var right = 1; right < track.length; right++) {
    while (left < right &&
        track[right].cumDistanceM - track[left + 1].cumDistanceM >= targetM) {
      left++;
    }

    final spanDist = track[right].cumDistanceM - track[left].cumDistanceM;
    if (spanDist < targetM) continue;

    final excessDist = spanDist - targetM;
    final prevSegDist = track[right].cumDistanceM - track[right - 1].cumDistanceM;
    final prevSegTime = track[right].cumSeconds - track[right - 1].cumSeconds;

    double endTime = track[right].cumSeconds;
    if (excessDist > 0 && prevSegDist > 0 && excessDist <= prevSegDist) {
      // Interpolate exact crossing point of targetM within the final segment.
      endTime -= (excessDist / prevSegDist) * prevSegTime;
    }

    final elapsed = endTime - track[left].cumSeconds;
    if (elapsed > 0 && (bestTime == null || elapsed < bestTime)) {
      bestTime = elapsed;
    }
  }

  return bestTime;
}

double _haversineMeters(double lat1, double lon1, double lat2, double lon2) {
  const earthRadiusM = 6371000.0;
  final dLat = _degToRad(lat2 - lat1);
  final dLon = _degToRad(lon2 - lon1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_degToRad(lat1)) *
          math.cos(_degToRad(lat2)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthRadiusM * c;
}

double _degToRad(double deg) => deg * (math.pi / 180.0);
