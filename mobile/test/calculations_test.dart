import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_use_case_calculations.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_use_case_format_activity.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_use_case_recap_metrics.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_use_case_session_metrics.dart';

void main() {
  group('Stationary workout readings', () {
    test('rejects small GPS drift and accepts an accumulated slow walk', () {
      expect(
        TrackingCalcs.confirmsMovement(
          distanceM: 1.018,
          elapsedSeconds: 11,
          previousAccuracyM: 2,
          accuracyM: 2,
        ),
        isFalse,
      );
      expect(
        TrackingCalcs.confirmsMovement(
          distanceM: 7,
          elapsedSeconds: 11,
          previousAccuracyM: 5,
          accuracyM: 5,
        ),
        isFalse,
      );
      expect(
        TrackingCalcs.confirmsMovement(
          distanceM: 8,
          elapsedSeconds: 24,
          previousAccuracyM: 5,
          accuracyM: 5,
        ),
        isTrue,
      );
      expect(
        TrackingCalcs.confirmsMovement(
          distanceM: 35,
          elapsedSeconds: 1,
          previousAccuracyM: 5,
          accuracyM: 5,
        ),
        isFalse,
      );
    });

    test('records active route points at finer spacing on straight and turning paths', () {
      // Straight path: requires >= 4m even if accuracy is 15m
      expect(
        TrackingCalcs.confirmsRoutePoint(
          distanceM: 3.5,
          elapsedSeconds: 2,
          accuracyM: 15,
        ),
        isFalse,
      );
      expect(
        TrackingCalcs.confirmsRoutePoint(
          distanceM: 4.5,
          elapsedSeconds: 2,
          accuracyM: 15,
        ),
        isTrue,
      );

      // Turning >= 20 degrees: accepts >= 2.5m so corners are plotted
      expect(
        TrackingCalcs.confirmsRoutePoint(
          distanceM: 2.8,
          elapsedSeconds: 2,
          accuracyM: 15,
          bearingChangeDeg: 45,
        ),
        isTrue,
      );

      // Rejects small drift when accuracy is noisy (20-30 m)
      expect(
        TrackingCalcs.confirmsRoutePoint(
          distanceM: 4.5,
          elapsedSeconds: 2,
          accuracyM: 25,
        ),
        isFalse,
      );

      // Still rejects GPS jumps (> 12 m/s)
      expect(
        TrackingCalcs.confirmsRoutePoint(
          distanceM: 30,
          elapsedSeconds: 1,
          accuracyM: 10,
          bearingChangeDeg: 30,
        ),
        isFalse,
      );
    });

    test('keeps time and measured steps without inventing GPS metrics', () {
      const metrics = SessionMetrics(
        distance: 0,
        duration: 11,
        steps: 18,
        elevation: 0,
        weight: 70,
      );
      expect(metrics.duration, 11);
      expect(metrics.steps, 18);
      expect(metrics.cadence, closeTo(98.18, 0.01));
      expect(metrics.pace, isNull);
      expect(metrics.stride, isNull);
      expect(metrics.calories, isNull);

      final recap = recapMetrics(distanceM: 1.018, calories: 1);
      expect(recap, (calories: null, cadence: null, stride: null));
      expect(RunFormatUtils.formatPace(1.018, 11, false), '-:--');
      expect(RunFormatUtils.formatPace(19, 20, false), '-:--');
      expect(RunFormatUtils.formatPace(20, 12, false), '10:00');
    });
  });

  group('TrackingCalcs Distance Tests', () {
    test('calculateDistance returns 0 for same point', () {
      final distance = TrackingCalcs.calculateDistance(37.7749, -122.4194, 37.7749, -122.4194);
      expect(distance, closeTo(0.0, 0.01));
    });

    test('calculateDistance calculates correct distance between San Francisco and Los Angeles', () {
      // SF: 37.7749, -122.4194
      // LA: 34.0522, -118.2437
      // Approximately 559 km (559,000 meters)
      final distance = TrackingCalcs.calculateDistance(37.7749, -122.4194, 34.0522, -118.2437);
      expect(distance, closeTo(559000.0, 5000.0)); // within 5km tolerance
    });

    test('calculateDistance calculates correct distance for short run interval', () {
      // Small movement
      final distance = TrackingCalcs.calculateDistance(12.9716, 77.5946, 12.9717, 77.5947);
      expect(distance, closeTo(15.2, 0.5)); // around 15 meters
    });
  });

  group('TrackingCalcs GPS Jump Filter Tests', () {
    test('Rejects points with weak accuracy (> 30m)', () {
      final isJump = TrackingCalcs.isGpsJump(10.0, 5.0, 35.0);
      expect(isJump, isTrue);
    });

    test('Rejects points with excessive speed (> 12 m/s)', () {
      // 100 meters in 5 seconds = 20 m/s (excessive speed for running)
      final isJump = TrackingCalcs.isGpsJump(100.0, 5.0, 10.0);
      expect(isJump, isTrue);
    });

    test('Accepts normal running data', () {
      // 15 meters in 5 seconds = 3 m/s (normal running speed)
      final isJump = TrackingCalcs.isGpsJump(15.0, 5.0, 8.0);
      expect(isJump, isFalse);
    });

    test('Handles zero time delta gracefully without throwing', () {
      final isJump = TrackingCalcs.isGpsJump(10.0, 0.0, 15.0);
      expect(isJump, isFalse);
    });
  });

  group('TrackingCalcs Calorie Estimation Tests', () {
    test('Returns null if user weight is unknown', () {
      final calories = TrackingCalcs.estimateCalories(
        weightKg: null,
        distanceM: 5000.0,
        durationS: 1800,
      );
      expect(calories, isNull);
    });

    test('Returns null if duration is zero or negative', () {
      final calories = TrackingCalcs.estimateCalories(
        weightKg: 70.0,
        distanceM: 1000.0,
        durationS: 0,
      );
      expect(calories, isNull);
    });

    test('Estimates correct calories for jogger (70kg, 5km in 30 mins)', () {
      // Speed = 5000 / 1800 = 2.78 m/s (Run category, MET = 10)
      // Calories = 10 * 70 * (1800 / 3600) = 350 Kcal
      final calories = TrackingCalcs.estimateCalories(
        weightKg: 70.0,
        distanceM: 5000.0,
        durationS: 1800,
      );
      expect(calories, closeTo(350.0, 1.0));
    });

    test('Estimates correct calories for walker (70kg, 2km in 30 mins)', () {
      // Speed = 2000 / 1800 = 1.11 m/s (Walk category, MET = 3.5)
      // Calories = 3.5 * 70 * 0.5 = 122.5 Kcal
      final calories = TrackingCalcs.estimateCalories(
        weightKg: 70.0,
        distanceM: 2000.0,
        durationS: 1800,
      );
      expect(calories, closeTo(122.5, 1.0));
    });
  });
}
