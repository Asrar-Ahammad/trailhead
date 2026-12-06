import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Smooths a GPS route polyline for rendering using a centripetal
/// Catmull-Rom spline (`alpha = 0.5`).
///
/// Raw GPS points are preserved at the storage/metrics layer so distance,
/// pace, and splits remain exact; this function is purely for visual rendering.
List<LatLng> smoothRoutePolyline(
  List<LatLng> points, {
  int? segmentsPerSpan,
}) {
  if (points.length < 3) {
    return points;
  }

  // Deduplicate consecutive identical/near-identical points to avoid zero-length
  // chord divisions in centripetal parameterization.
  final clean = <LatLng>[points.first];
  for (var i = 1; i < points.length; i++) {
    final prev = clean.last;
    final curr = points[i];
    final dLat = curr.latitude - prev.latitude;
    final dLng = curr.longitude - prev.longitude;
    if (dLat * dLat + dLng * dLng > 1e-12) {
      clean.add(curr);
    }
  }
  if (clean.length < 3) {
    return clean;
  }

  final subdivisions = segmentsPerSpan ??
      (clean.length < 500
          ? 6
          : clean.length < 2000
              ? 4
              : 2);
  if (subdivisions <= 1) {
    return clean;
  }

  // Reflect start and end points so the first and last spans curve naturally.
  final work = <LatLng>[
    LatLng(
      2 * clean[0].latitude - clean[1].latitude,
      2 * clean[0].longitude - clean[1].longitude,
    ),
    ...clean,
    LatLng(
      2 * clean.last.latitude - clean[clean.length - 2].latitude,
      2 * clean.last.longitude - clean[clean.length - 2].longitude,
    ),
  ];

  final smoothed = <LatLng>[clean.first];
  for (var i = 0; i < work.length - 3; i++) {
    final p0 = work[i];
    final p1 = work[i + 1];
    final p2 = work[i + 2];
    final p3 = work[i + 3];

    if (_isNearlyCollinear(p0, p1, p2) && _isNearlyCollinear(p1, p2, p3)) {
      smoothed.add(p2);
      continue;
    }

    smoothed.addAll(
      smoothRouteSpan(p0, p1, p2, p3, segments: subdivisions),
    );
  }

  return smoothed;
}

/// Smooths a single Catmull-Rom span `p1 -> p2` using neighbors `p0` and `p3`.
/// Returns the interpolated points ending at `p2` (excluding `p1`).
List<LatLng> smoothRouteSpan(
  LatLng p0,
  LatLng p1,
  LatLng p2,
  LatLng p3, {
  int segments = 4,
}) {
  if (segments <= 1 ||
      (_isNearlyCollinear(p0, p1, p2) && _isNearlyCollinear(p1, p2, p3))) {
    return [p2];
  }
  return [
    for (var step = 1; step < segments; step++)
      _centripetalCatmullRom(p0, p1, p2, p3, step / segments),
    p2,
  ];
}

bool _isNearlyCollinear(LatLng a, LatLng b, LatLng c) {
  final abLat = b.latitude - a.latitude;
  final abLng = b.longitude - a.longitude;
  final bcLat = c.latitude - b.latitude;
  final bcLng = c.longitude - b.longitude;
  final lenProduct =
      math.sqrt((abLat * abLat + abLng * abLng) * (bcLat * bcLat + bcLng * bcLng));
  if (lenProduct < 1e-18) return true;
  final cross = (abLat * bcLng - abLng * bcLat).abs();
  // sin(theta) < 0.03 (~1.7 deg): straight enough to skip extra sub-points.
  return cross / lenProduct < 0.03;
}

LatLng _centripetalCatmullRom(
  LatLng p0,
  LatLng p1,
  LatLng p2,
  LatLng p3,
  double u,
) {
  const t0 = 0.0;
  final t1 = t0 + _knotInterval(p0, p1);
  final t2 = t1 + _knotInterval(p1, p2);
  final t3 = t2 + _knotInterval(p2, p3);

  final t = t1 + u * (t2 - t1);

  final a1 = _lerpPoint(p0, p1, t0, t1, t);
  final a2 = _lerpPoint(p1, p2, t1, t2, t);
  final a3 = _lerpPoint(p2, p3, t2, t3, t);

  final b1 = _lerpPoint(a1, a2, t0, t2, t);
  final b2 = _lerpPoint(a2, a3, t1, t3, t);

  return _lerpPoint(b1, b2, t1, t2, t);
}

double _knotInterval(LatLng a, LatLng b) {
  final dLat = b.latitude - a.latitude;
  final dLng = b.longitude - a.longitude;
  final dist = math.sqrt(dLat * dLat + dLng * dLng);
  // sqrt(dist) corresponds to alpha = 0.5 (centripetal Catmull-Rom).
  return math.max(math.sqrt(dist), 1e-6);
}

LatLng _lerpPoint(LatLng a, LatLng b, double ta, double tb, double t) {
  final span = tb - ta;
  if (span.abs() < 1e-12) return a;
  final w0 = (tb - t) / span;
  final w1 = (t - ta) / span;
  return LatLng(
    a.latitude * w0 + b.latitude * w1,
    a.longitude * w0 + b.longitude * w1,
  );
}
