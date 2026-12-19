import '../../goals/domain/goals_use_case_calculate_progress.dart';

typedef WeeklySummary = ({
  double distanceKm,
  int runCount,
  int streakDays,
  bool streakAtRisk,
  List<double> chartData,
});

WeeklySummary calculateWeeklySummary(
  List<GoalActivity> allRuns, {
  required DateTime now,
  required int restDaysLimit,
  String dailyMetric = 'steps',
  double dailyTarget = 0,
}) => weeklySummaryForDistances(
  allRuns.map(
    (run) => (startedAt: run.startedAt, distanceMeters: run.distanceMeters),
  ),
  now: now,
  restDaysLimit: restDaysLimit,
);

WeeklySummary weeklySummaryForDistances(
  Iterable<({DateTime? startedAt, double distanceMeters})> allRuns, {
  required DateTime now,
  required int restDaysLimit,
}) {
  if (allRuns.isEmpty) {
    return (
      distanceKm: 0.0,
      runCount: 0,
      streakDays: 0,
      streakAtRisk: false,
      chartData: List.filled(7, 0.0),
    );
  }

  final startOfWeek = now
      .subtract(Duration(days: now.weekday - 1))
      .copyWith(hour: 0, minute: 0, second: 0, millisecond: 0, microsecond: 0);

  double totalDistance = 0;
  int runCount = 0;
  List<double> chartData = List.filled(7, 0.0);

  final runDays = <DateTime>{};
  for (final run in allRuns) {
    if (run.startedAt != null && !run.startedAt!.isBefore(startOfWeek)) {
      runCount++;
      final distKm = run.distanceMeters / 1000.0;
      totalDistance += distKm;
      final dayIndex = run.startedAt!.weekday - 1;
      chartData[dayIndex] += distKm;
    }
    if (run.startedAt != null) {
      runDays.add(
        run.startedAt!.copyWith(
          hour: 0,
          minute: 0,
          second: 0,
          millisecond: 0,
          microsecond: 0,
        ),
      );
    }
  }

  final sortedDays = runDays.toList()..sort();

  int currentCount = 0;
  DateTime? prevDate;
  int currentMonth = -1;
  int restDaysRemaining = restDaysLimit;

  for (final date in sortedDays) {
    if (date.month != currentMonth) {
      currentMonth = date.month;
      restDaysRemaining = restDaysLimit;
    }

    if (prevDate == null) {
      currentCount = 1;
    } else {
      final diff = date.difference(prevDate).inDays;
      if (diff == 1) {
        currentCount++;
      } else if (diff > 1) {
        final missedDays = diff - 1;
        if (missedDays <= restDaysRemaining) {
          restDaysRemaining -= missedDays;
          currentCount += missedDays + 1;
        } else {
          currentCount = 1;
          restDaysRemaining = (restDaysRemaining - missedDays) > 0
              ? (restDaysRemaining - missedDays)
              : 0;
        }
      }
    }
    prevDate = date;
  }

  final currentDate = now.copyWith(
    hour: 0,
    minute: 0,
    second: 0,
    millisecond: 0,
    microsecond: 0,
  );
  if (currentDate.month != currentMonth) {
    currentMonth = currentDate.month;
    restDaysRemaining = restDaysLimit;
  }

  bool streakAtRisk = false;
  if (prevDate != null) {
    final finalDiff = currentDate.difference(prevDate).inDays;
    if (finalDiff == 0) {
      streakAtRisk = false;
    } else if (finalDiff == 1) {
      streakAtRisk = currentCount > 0 && restDaysRemaining == 0;
    } else {
      final missedDays = finalDiff - 1;
      if (missedDays > restDaysRemaining) {
        currentCount = 0;
      } else {
        // Streak is still alive via available rest days.
        restDaysRemaining -= missedDays;
        currentCount += missedDays;
        streakAtRisk = currentCount > 0 && restDaysRemaining == 0;
      }
    }
  } else {
    currentCount = 0;
  }

  return (
    distanceKm: totalDistance,
    runCount: runCount,
    streakDays: currentCount,
    streakAtRisk: streakAtRisk,
    chartData: chartData,
  );
}

extension WeeklySummaryMetrics on WeeklySummary {
  int get activeDays => chartData.where((distance) => distance > 0).length;
  double distanceForUnit(bool useMiles) =>
      useMiles ? distanceKm * 0.621371 : distanceKm;
  double averageDistance(bool useMiles) =>
      runCount == 0 ? 0 : distanceForUnit(useMiles) / runCount;
}
