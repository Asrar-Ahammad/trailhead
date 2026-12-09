import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/home/domain/home_use_case_weekly_summary.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/home_widget_weekly_summary.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';

void main() {
  test(
    'any activity counts toward streak and uses available rest days',
    () {
      final summary = calculateWeeklySummary(
        [
          (
            startedAt: DateTime(2026, 11, 25),
            steps: 100,
            distanceMeters: 5000.0,
            durationSeconds: 1800,
          ),
          (
            startedAt: DateTime(2026, 11, 23, 10),
            steps: 0,
            distanceMeters: 2000.0,
            durationSeconds: 720,
          ),
          (
            startedAt: DateTime(2026, 11, 23, 8),
            steps: 0,
            distanceMeters: 3000.0,
            durationSeconds: 1080,
          ),
        ],
        now: DateTime(2026, 11, 25, 12),
        restDaysLimit: 1,
      );
      expect(summary.distanceKm, 10);
      expect(summary.runCount, 3);
      expect(summary.chartData, [5, 0, 5, 0, 0, 0, 0]);
      expect(summary.streakDays, 3);
      expect(summary.streakAtRisk, isFalse);
    },
  );

  test(
    'warns the day before streak resets when no rest days remain, then resets next day',
    () {
      final runs = [
        (
          startedAt: DateTime(2026, 12, 7),
          steps: 0,
          distanceMeters: 1500.0,
          durationSeconds: 600,
        ),
        (
          startedAt: DateTime(2026, 12, 8),
          steps: 0,
          distanceMeters: 2000.0,
          durationSeconds: 800,
        ),
      ];

      // Day after last activity with 0 rest days left: streak still alive, warning shown
      final previousDay = calculateWeeklySummary(
        runs,
        now: DateTime(2026, 12, 9, 10),
        restDaysLimit: 0,
      );
      expect(previousDay.streakDays, 2);
      expect(previousDay.streakAtRisk, isTrue);

      // Next day without activity and 0 rest days: streak resets to 0
      final resetDay = calculateWeeklySummary(
        runs,
        now: DateTime(2026, 12, 10, 10),
        restDaysLimit: 0,
      );
      expect(resetDay.streakDays, 0);
      expect(resetDay.streakAtRisk, isFalse);
    },
  );

  test(
    'rest day covers missed day without warning until rest days run out',
    () {
      final runs = [
        (
          startedAt: DateTime(2026, 12, 7),
          steps: 0,
          distanceMeters: 3000.0,
          durationSeconds: 1000,
        ),
      ];

      // Dec 8: restDaysLimit is 1 so tomorrow (Dec 9) can use a rest day -> no warning
      final dec8 = calculateWeeklySummary(
        runs,
        now: DateTime(2026, 12, 8, 10),
        restDaysLimit: 1,
      );
      expect(dec8.streakDays, 1);
      expect(dec8.streakAtRisk, isFalse);

      // Dec 9: missed Dec 8 (uses the 1 rest day) -> streak is 2, now 0 rest days left -> warning
      final dec9 = calculateWeeklySummary(
        runs,
        now: DateTime(2026, 12, 9, 10),
        restDaysLimit: 1,
      );
      expect(dec9.streakDays, 2);
      expect(dec9.streakAtRisk, isTrue);

      // Dec 10: missed Dec 8 & Dec 9 (> 1 rest day) -> resets to 0
      final dec10 = calculateWeeklySummary(
        runs,
        now: DateTime(2026, 12, 10, 10),
        restDaysLimit: 1,
      );
      expect(dec10.streakDays, 0);
      expect(dec10.streakAtRisk, isFalse);
    },
  );

  testWidgets('HomeWeeklySummary shows streak badge and warning banner', (
    tester,
  ) async {
    final summary = (
      distanceKm: 5.0,
      runCount: 2,
      streakDays: 3,
      streakAtRisk: true,
      chartData: List.filled(7, 0.0),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark().copyWith(extensions: const [AppColors.dark]),
        home: Scaffold(
          body: HomeWeeklySummary(
            summary: summary,
            colors: AppColors.dark,
            useMiles: false,
          ),
        ),
      ),
    );

    expect(find.text('3 DAY STREAK'), findsOneWidget);
    expect(
      find.text(
        'No rest days left — log an activity today or streak resets tomorrow.',
      ),
      findsOneWidget,
    );
  });
}
