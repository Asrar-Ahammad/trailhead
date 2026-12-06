import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/route_polyline_smoother.dart';

void main() {
  test('returns fewer than 3 points unchanged', () {
    const empty = <LatLng>[];
    expect(smoothRoutePolyline(empty), isEmpty);

    const two = [LatLng(12.9, 77.6), LatLng(12.9001, 77.6001)];
    expect(smoothRoutePolyline(two), two);
  });

  test('deduplicates consecutive identical points and preserves endpoints', () {
    const raw = [
      LatLng(12.9000, 77.6000),
      LatLng(12.9000, 77.6000),
      LatLng(12.9005, 77.6002),
      LatLng(12.9008, 77.6008),
    ];
    final smoothed = smoothRoutePolyline(raw);
    expect(smoothed.first, raw.first);
    expect(smoothed.last, raw.last);
    expect(smoothed.length, greaterThan(3));
    for (final pt in smoothed) {
      expect(pt.latitude.isFinite, isTrue);
      expect(pt.longitude.isFinite, isTrue);
    }
  });

  test('skips extra subdivisions on collinear segments', () {
    const straight = [
      LatLng(12.9000, 77.6000),
      LatLng(12.9002, 77.6002),
      LatLng(12.9004, 77.6004),
      LatLng(12.9006, 77.6006),
    ];
    expect(smoothRoutePolyline(straight).length, straight.length);
  });
}
