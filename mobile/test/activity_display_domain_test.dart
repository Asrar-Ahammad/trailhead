import 'package:trailhead_mobile/features/history/domain/history_use_case_route_analytics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/history/domain/history_use_case_elevation_gain.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_use_case_format_activity.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/route_elevation_sampler.dart';

void main() {
  test('records elevation at the first fix and every 200 metres', () {
    final sampler = RouteElevationSampler();
    expect(sampler.sample(0, 10), 10);
    expect(sampler.sample(40, 75), isNull);
    expect(sampler.sample(200, 14), 14);
    expect(sampler.sample(350, 100), isNull);
    expect(sampler.sample(400, 13), 13);
    expect(sampler.gain, 4);
  });

  test('missing altitude between samples does not create a drop in splits', () {
    final start = DateTime.utc(2026, 11, 29);
    RouteMetricPoint point(int second, double lng, double? elevation) => (
      lat: 0, lng: lng, timestamp: start.add(Duration(seconds: second)),
      speed: null, elevation: elevation, cadence: null, isPaused: false,
    );
    final points = [point(0, 0, 100), point(120, 0.005, 108), point(260, 0.01, null)];
    expect(calculateActivitySplits(points).first.elevationChange, 8);
    expect(analyzeRoute(points).elevationGain, 8);
  });

  test('route charts and splits derive elapsed pace from sampled activity', () {
    final start = DateTime(2026, 11, 28);
    final route = <RouteMetricPoint>[
      (
        lat: 0,
        lng: 0,
        timestamp: start,
        speed: 2.5,
        elevation: 10,
        cadence: 160,
        isPaused: false,
      ),
      (
        lat: 0,
        lng: 0.01,
        timestamp: start.add(const Duration(minutes: 5)),
        speed: null,
        elevation: 12,
        cadence: 170,
        isPaused: false,
      ),
    ];
    final analytics = analyzeRoute(
      route,
      startTime: start,
      endTime: route.last.timestamp,
      distanceM: 1200,
    );
    expect(analytics.elapsedPace, 250);
    expect(analytics.pace, hasLength(2));
    expect(analytics.maxCadence, 170);
    expect(calculateActivitySplits(route).first.paceSPerKm, 300);
  });
  test('rounded pace carries seconds into the minute and converts miles', () {
    expect(RunFormatUtils.formatPaceSeconds(299.7, useMiles: false), '05:00');
    expect(RunFormatUtils.formatPaceSeconds(240, useMiles: true), '06:26');
    expect(
      RunFormatUtils.formatPaceSeconds(double.nan, useMiles: false),
      '-:--',
    );
  });

  test('elevation gain uses smoothed positive climbs', () {
    expect(calculateElevationGain([10, 11, 14, 12]), 2.5);
    expect(calculateElevationGain([12, 11, 10]), isNull);
  });
}
