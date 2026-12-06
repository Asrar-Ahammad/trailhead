import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/stats/data/models/weekly_report_model.dart';
import 'package:trailhead_mobile/features/stats/domain/stats_use_case_weekly_report.dart';

void main() {
  group('monthWeekNumber', () {
    test('starts at 1 for days 1..7 of any month', () {
      expect(monthWeekNumber(DateTime(2026, 12, 1)), 1);
      expect(monthWeekNumber(DateTime(2026, 12, 7)), 1);
      expect(monthWeekNumber(DateTime(2026, 1, 5)), 1);
    });

    test('increments every 7 days within a month', () {
      expect(monthWeekNumber(DateTime(2026, 12, 8)), 2);
      expect(monthWeekNumber(DateTime(2026, 12, 14)), 2);
      expect(monthWeekNumber(DateTime(2026, 12, 15)), 3);
      expect(monthWeekNumber(DateTime(2026, 12, 22)), 4);
      expect(monthWeekNumber(DateTime(2026, 12, 29)), 5);
      expect(monthWeekNumber(DateTime(2026, 12, 31)), 5);
    });
  });

  group('WeeklyReportModel.weekOfMonth', () {
    test('uses startDate rather than ISO weekNumber from start of year', () {
      final report = WeeklyReportModel(
        id: '1',
        year: 2026,
        weekNumber: 49,
        startDate: DateTime(2026, 11, 30),
        endDate: DateTime(2026, 12, 6, 23, 59, 59),
        totalDistanceM: 10000,
        totalDurationS: 3000,
        totalCalories: 600,
        totalSteps: 11000,
        runCount: 2,
        walkCount: 0,
        avgPaceSPerKm: 300,
        avgCadenceSpm: 170,
        avgStrideLengthM: 1.1,
        dailyStats: const [],
      );

      expect(report.weekOfMonth, 5);

      final decFirstWeek = WeeklyReportModel(
        id: '2',
        year: 2026,
        weekNumber: 50,
        startDate: DateTime(2026, 12, 7),
        endDate: DateTime(2026, 12, 13, 23, 59, 59),
        totalDistanceM: 5000,
        totalDurationS: 1500,
        totalCalories: 300,
        totalSteps: 5500,
        runCount: 1,
        walkCount: 0,
        avgPaceSPerKm: 300,
        avgCadenceSpm: 170,
        avgStrideLengthM: 1.1,
        dailyStats: const [],
      );

      expect(decFirstWeek.weekOfMonth, 1);
    });
  });
}
