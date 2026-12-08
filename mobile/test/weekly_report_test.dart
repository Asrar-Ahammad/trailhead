import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/stats/data/models/weekly_report_model.dart';
import 'package:trailhead_mobile/features/stats/domain/stats_use_case_weekly_report.dart';

void main() {
  group('monthWeekNumber', () {
    test('counts calendar Monday-to-Sunday weeks within a month', () {
      // Dec 2026 starts on Tuesday: Dec 1..6 is Week 1, Dec 7..13 is Week 2.
      expect(monthWeekNumber(DateTime(2026, 12, 1)), 1);
      expect(monthWeekNumber(DateTime(2026, 12, 6)), 1);
      expect(monthWeekNumber(DateTime(2026, 12, 7)), 2);
      expect(monthWeekNumber(DateTime(2026, 12, 13)), 2);
      expect(monthWeekNumber(DateTime(2026, 12, 14)), 3);
      expect(monthWeekNumber(DateTime(2026, 12, 21)), 4);
      expect(monthWeekNumber(DateTime(2026, 12, 28)), 5);

      // Month starting on Monday (June 2026): June 1..7 is Week 1, June 8 is Week 2.
      expect(monthWeekNumber(DateTime(2026, 6, 1)), 1);
      expect(monthWeekNumber(DateTime(2026, 6, 7)), 1);
      expect(monthWeekNumber(DateTime(2026, 6, 8)), 2);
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

      expect(report.weekOfMonth, 6);

      final decFirstWeek = WeeklyReportModel(
        id: '2',
        year: 2026,
        weekNumber: 49,
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 6, 23, 59, 59),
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

      final decSecondWeek = WeeklyReportModel(
        id: '3',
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

      expect(decSecondWeek.weekOfMonth, 2);
    });
  });
}
