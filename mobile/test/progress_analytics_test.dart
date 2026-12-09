import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/goals/domain/goals_repository_targets.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/you/domain/you_use_case_progress_analytics.dart';
import 'package:trailhead_mobile/features/you/presentation/widgets/you_widget_progress_pace_chart.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';

RunIsar _makeRun({
  required DateTime startTime,
  required double distanceM,
  required int durationS,
  double elevationGainM = 0,
  String activityType = 'run',
}) {
  return RunIsar()
    ..startTime = startTime
    ..distanceM = distanceM
    ..durationS = durationS
    ..elevationGainM = elevationGainM
    ..activityType = activityType;
}

void main() {
  final now = DateTime(2026, 12, 8, 10, 0); // Tuesday

  group('computeProgressSummary', () {
    test('aggregates current and prior 4-week windows accurately', () {
      final runs = [
        _makeRun(
          startTime: DateTime(2026, 12, 7, 7, 0),
          distanceM: 10000,
          durationS: 3000,
          elevationGainM: 120,
        ),
        _makeRun(
          startTime: DateTime(2026, 12, 6, 7, 0),
          distanceM: 5000,
          durationS: 1800,
          elevationGainM: 40,
          activityType: 'walk',
        ),
        // Prior 4-week window (more than 28 days before Dec 14)
        _makeRun(
          startTime: DateTime(2026, 11, 10, 7, 0),
          distanceM: 10000,
          durationS: 3200,
        ),
      ];

      final summary = computeProgressSummary(runs, ProgressRange.fourWeeks, now);
      expect(summary.totalDistanceM, 15000);
      expect(summary.previousDistanceM, 10000);
      expect(summary.distanceDeltaPct, closeTo(50.0, 0.01));
      expect(summary.runCount, 1);
      expect(summary.walkCount, 1);
      expect(summary.totalDurationS, 4800);
      expect(summary.totalElevationM, 160);
      expect(summary.longestDistanceM, 10000);
      expect(summary.activeDays, 2);
      expect(summary.avgPaceSPerKm, closeTo(320.0, 0.01));
    });
  });

  group('computeWeeklyStreak', () {
    test('counts consecutive active weeks ending this or last week', () {
      final runs = [
        _makeRun(startTime: DateTime(2026, 12, 7), distanceM: 5000, durationS: 1500),
        _makeRun(startTime: DateTime(2026, 12, 1), distanceM: 5000, durationS: 1500),
        _makeRun(startTime: DateTime(2026, 11, 25), distanceM: 5000, durationS: 1500),
        // Gap on week of Nov 16
        _makeRun(startTime: DateTime(2026, 11, 10), distanceM: 5000, durationS: 1500),
      ];

      expect(computeWeeklyStreak(runs, now), 3);
    });
  });

  group('computeWeeklyBuckets', () {
    test('returns 12 chronological buckets ending on current week', () {
      final runs = [
        _makeRun(startTime: DateTime(2026, 12, 8), distanceM: 6000, durationS: 1800),
        _makeRun(startTime: DateTime(2026, 12, 7), distanceM: 4000, durationS: 1200),
      ];

      final buckets = computeWeeklyBuckets(runs, now);
      expect(buckets.length, 12);
      expect(buckets.last.distanceM, 10000);
      expect(buckets.last.activityCount, 2);
      expect(buckets.last.avgPaceSPerKm, closeTo(300.0, 0.01));
    });
  });

  group('computeMonthlyGoalProgress', () {
    test('tracks current month distance against target', () {
      final runs = [
        _makeRun(startTime: DateTime(2026, 12, 2), distanceM: 12000, durationS: 3600),
        _makeRun(startTime: DateTime(2026, 12, 8), distanceM: 13000, durationS: 3900),
        // Previous month ignored
        _makeRun(startTime: DateTime(2026, 11, 28), distanceM: 20000, durationS: 6000),
      ];

      const goals = Goals(
        dailyGoalMetric: 'steps',
        dailyGoalTarget: 5000,
        monthlyGoalMetric: 'distance',
        monthlyGoalTarget: 50,
      );

      final progress = computeMonthlyGoalProgress(
        runs,
        goals,
        now,
        useMiles: false,
      );

      expect(progress.current, closeTo(25.0, 0.01));
      expect(progress.progressFraction, closeTo(0.5, 0.01));
      expect(progress.remaining, closeTo(25.0, 0.01));
      expect(progress.daysLeftInMonth, 23);
    });
  });

  testWidgets('YouProgressPaceChart displays x-axis date labels', (
    tester,
  ) async {
    final points = [
      PaceTrendPoint(
        date: DateTime(2026, 12, 1),
        paceSPerKm: 330,
        distanceM: 5000,
      ),
      PaceTrendPoint(
        date: DateTime(2026, 12, 4),
        paceSPerKm: 315,
        distanceM: 6000,
      ),
      PaceTrendPoint(
        date: DateTime(2026, 12, 8),
        paceSPerKm: 300,
        distanceM: 8000,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark().copyWith(extensions: const [AppColors.dark]),
        home: Scaffold(
          body: YouProgressPaceChart(points: points, useMiles: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dec 1'), findsOneWidget);
    expect(find.text('Dec 4'), findsOneWidget);
    expect(find.text('Dec 8'), findsOneWidget);
  });

  testWidgets('YouProgressPaceChart keeps last x-axis label when runs share a day', (
    tester,
  ) async {
    final points = [
      PaceTrendPoint(
        date: DateTime(2026, 12, 5, 8),
        paceSPerKm: 850,
        distanceM: 500,
      ),
      PaceTrendPoint(
        date: DateTime(2026, 12, 7, 7),
        paceSPerKm: 790,
        distanceM: 500,
      ),
      PaceTrendPoint(
        date: DateTime(2026, 12, 7, 18),
        paceSPerKm: 810,
        distanceM: 500,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark().copyWith(extensions: const [AppColors.dark]),
        home: Scaffold(
          body: YouProgressPaceChart(points: points, useMiles: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dec 5'), findsOneWidget);
    expect(find.text('Dec 7'), findsOneWidget);
  });
}
