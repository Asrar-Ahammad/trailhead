import 'dart:math' as math;
import 'package:latlong2/latlong.dart';
import '../../run_tracking/domain/route_polyline_smoother.dart';
import 'heatmap_entity_route.dart';

/// Builds filtered, frequency-tiered multi-color heat segments and bounds
/// from pre-simplified [allRoutes].
HeatmapData buildHeatmapData(
  List<HeatmapRoute> allRoutes,
  HeatmapFilter filter, {
  DateTime? now,
}) {
  final filtered = _filterRoutes(allRoutes, filter, now: now);

  if (filtered.isEmpty) return HeatmapData.empty;

  double minLat = double.infinity;
  double maxLat = -double.infinity;
  double minLng = double.infinity;
  double maxLng = -double.infinity;
  double totalDistanceM = 0;

  for (final route in filtered) {
    totalDistanceM += route.distanceM;
    final pts = route.points;
    for (var i = 0; i < pts.length; i++) {
      final p = pts[i];
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
  }

  // Smooth every route first so curves are continuous with zero cell-key gaps.
  final smoothedRoutes = <({String id, List<LatLng> pts})>[
    for (final route in filtered)
      if (route.points.length >= 2)
        (
          id: route.clientRunId,
          pts: smoothRoutePolyline(route.points, segmentsPerSpan: 5),
        ),
  ];

  // Count distinct routes passing within 25 m of each smoothed point so GPS
  // jitter and differing vertex spacing still warm up overlapping corridors.
  const proximitySqM = 25.0 * 25.0;
  int maxRunCount = 1;
  final routeCounts = <List<int>>[];

  for (final route in smoothedRoutes) {
    final counts = List<int>.filled(route.pts.length, 1);
    if (smoothedRoutes.length > 1) {
      for (var pIdx = 0; pIdx < route.pts.length; pIdx++) {
        final pt = route.pts[pIdx];
        final owners = <String>{route.id};
        for (final other in smoothedRoutes) {
          if (other.id == route.id) continue;
          final oPts = other.pts;
          for (var j = 1; j < oPts.length; j++) {
            if (_perpendicularDistanceSqMeters(pt, oPts[j - 1], oPts[j]) <=
                proximitySqM) {
              owners.add(other.id);
              break;
            }
          }
        }
        counts[pIdx] = owners.length;
        if (owners.length > maxRunCount) maxRunCount = owners.length;
      }
    }
    routeCounts.add(counts);
  }

  // Group consecutive spans sharing the same relative heat tier into continuous
  // multi-point polylines so there are zero breaks or dropped corners.
  final segments = <HeatmapSegment>[];
  for (var rIdx = 0; rIdx < smoothedRoutes.length; rIdx++) {
    final pts = smoothedRoutes[rIdx].pts;
    final counts = routeCounts[rIdx];
    if (pts.length < 2) continue;

    int? activeTier;
    var activeCount = 1;
    var chain = <LatLng>[pts.first];

    for (var i = 1; i < pts.length; i++) {
      final spanCount = math.max(counts[i - 1], counts[i]);
      final tier = _relativeHeatTier(spanCount, maxRunCount);
      if (activeTier == null) {
        activeTier = tier;
        activeCount = spanCount;
        chain.add(pts[i]);
      } else if (tier == activeTier) {
        if (spanCount > activeCount) activeCount = spanCount;
        chain.add(pts[i]);
      } else {
        if (chain.length >= 2) {
          segments.add(
            HeatmapSegment(
              points: chain,
              heatLevel: activeTier,
              runCount: activeCount,
            ),
          );
        }
        // Start next chain at pts[i - 1] so adjacent tiers join seamlessly.
        activeTier = tier;
        activeCount = spanCount;
        chain = <LatLng>[pts[i - 1], pts[i]];
      }
    }
    if (activeTier != null && chain.length >= 2) {
      segments.add(
        HeatmapSegment(
          points: chain,
          heatLevel: activeTier,
          runCount: activeCount,
        ),
      );
    }
  }

  // Draw coolest segments first so hotter corridors render cleanly on top.
  segments.sort((a, b) => a.heatLevel.compareTo(b.heatLevel));

  return HeatmapData(
    segments: segments,
    routeCount: filtered.length,
    totalDistanceM: totalDistanceM,
    maxRunCount: maxRunCount,
    minLat: minLat.isFinite ? minLat : null,
    maxLat: maxLat.isFinite ? maxLat : null,
    minLng: minLng.isFinite ? minLng : null,
    maxLng: maxLng.isFinite ? maxLng : null,
  );
}

/// Returns only [segments] that intersect the given geographic viewport,
/// padded by [marginRatio] so panning does not visibly pop lines in.
List<HeatmapSegment> cullSegmentsToBounds(
  List<HeatmapSegment> segments, {
  required double south,
  required double north,
  required double west,
  required double east,
  double marginRatio = 0.15,
}) {
  if (segments.isEmpty) return const [];
  final latPad = (north - south).abs() * marginRatio;
  final lngPad = (east - west).abs() * marginRatio;
  final minLat = south - latPad;
  final maxLat = north + latPad;
  final minLng = west - lngPad;
  final maxLng = east + lngPad;

  final visible = <HeatmapSegment>[];
  for (final segment in segments) {
    for (final p in segment.points) {
      if (p.latitude >= minLat &&
          p.latitude <= maxLat &&
          p.longitude >= minLng &&
          p.longitude <= maxLng) {
        visible.add(segment);
        break;
      }
    }
  }
  return visible;
}

List<HeatmapRoute> _filterRoutes(
  List<HeatmapRoute> allRoutes,
  HeatmapFilter filter, {
  DateTime? now,
}) {
  final referenceNow = now ?? DateTime.now();
  final cutoff = filter.range.days != null
      ? referenceNow.subtract(Duration(days: filter.range.days!))
      : null;

  return allRoutes.where((route) {
    if (route.points.length < 2) return false;
    final type = route.activityType.toLowerCase();
    if (filter.activityType == HeatmapActivityType.run && type != 'run') {
      return false;
    }
    if (filter.activityType == HeatmapActivityType.walk && type != 'walk') {
      return false;
    }
    if (cutoff != null) {
      final started = route.startTime;
      if (started == null || started.isBefore(cutoff)) return false;
    }
    return true;
  }).toList();
}

/// Finds all filtered activities with a route segment within
/// [maxDistanceMeters] of [tap] and summarizes their best stats.
HeatmapRouteMatch? findRoutesNearTap(
  LatLng tap,
  List<HeatmapRoute> allRoutes,
  HeatmapFilter filter, {
  double maxDistanceMeters = 35.0,
  DateTime? now,
}) {
  final filtered = _filterRoutes(allRoutes, filter, now: now);
  final maxDistSq = maxDistanceMeters * maxDistanceMeters;
  final matched = <HeatmapRoute>[];

  for (final route in filtered) {
    final pts = route.points;
    for (var i = 1; i < pts.length; i++) {
      if (_perpendicularDistanceSqMeters(tap, pts[i - 1], pts[i]) <=
          maxDistSq) {
        matched.add(route);
        break;
      }
    }
  }

  if (matched.isEmpty) return null;

  double totalDistanceM = 0;
  double longestDistanceM = 0;
  double? bestPace;
  double? maxElevation;
  final ids = <String>[];

  for (final route in matched) {
    ids.add(route.clientRunId);
    totalDistanceM += route.distanceM;
    if (route.distanceM > longestDistanceM) {
      longestDistanceM = route.distanceM;
    }
    final pace = route.avgPaceSPerKm;
    if (pace != null && pace.isFinite && pace > 0) {
      if (bestPace == null || pace < bestPace) {
        bestPace = pace;
      }
    }
    final elev = route.maxElevationM;
    if (elev != null && elev.isFinite && elev > -9999) {
      if (maxElevation == null || elev > maxElevation) {
        maxElevation = elev;
      }
    }
  }

  return HeatmapRouteMatch(
    runIds: ids,
    totalDistanceM: totalDistanceM,
    longestDistanceM: longestDistanceM,
    bestPaceSPerKm: bestPace,
    maxElevationM: maxElevation,
  );
}

int _relativeHeatTier(int runCount, int maxRunCount) {
  if (runCount <= 1 || maxRunCount <= 1) return 0;
  final ratio = (runCount - 1) / (maxRunCount - 1);
  if (ratio >= 0.75) return 3;
  if (ratio >= 0.45) return 2;
  return 1;
}

/// Douglas–Peucker polyline simplification using planar meter approximation.
List<LatLng> simplifyPolyline(
  List<LatLng> points, {
  double toleranceMeters = 8.0,
}) {
  if (points.length <= 2) return points;
  final keep = List<bool>.filled(points.length, false);
  keep[0] = true;
  keep[points.length - 1] = true;

  // Iterative stack avoids deep recursion on very long runs.
  final stack = <(int, int)>[(0, points.length - 1)];
  final toleranceSq = toleranceMeters * toleranceMeters;

  while (stack.isNotEmpty) {
    final (start, end) = stack.removeLast();
    if (end - start <= 1) continue;

    double maxDistSq = -1;
    int splitIndex = -1;
    final a = points[start];
    final b = points[end];

    for (var i = start + 1; i < end; i++) {
      final dSq = _perpendicularDistanceSqMeters(points[i], a, b);
      if (dSq > maxDistSq) {
        maxDistSq = dSq;
        splitIndex = i;
      }
    }

    if (maxDistSq > toleranceSq && splitIndex > start && splitIndex < end) {
      keep[splitIndex] = true;
      stack.add((start, splitIndex));
      stack.add((splitIndex, end));
    }
  }

  return [
    for (var i = 0; i < points.length; i++)
      if (keep[i]) points[i],
  ];
}

double _perpendicularDistanceSqMeters(LatLng p, LatLng a, LatLng b) {
  const metersPerDegLat = 111320.0;
  final refLatRad = ((a.latitude + b.latitude) * 0.5) * math.pi / 180.0;
  final metersPerDegLng = metersPerDegLat * math.cos(refLatRad);

  final px = (p.longitude - a.longitude) * metersPerDegLng;
  final py = (p.latitude - a.latitude) * metersPerDegLat;
  final bx = (b.longitude - a.longitude) * metersPerDegLng;
  final by = (b.latitude - a.latitude) * metersPerDegLat;

  final lenSq = bx * bx + by * by;
  if (lenSq == 0) return px * px + py * py;

  final t = ((px * bx + py * by) / lenSq).clamp(0.0, 1.0);
  final dx = px - t * bx;
  final dy = py - t * by;
  return dx * dx + dy * dy;
}
