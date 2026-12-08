import 'package:trailhead_mobile/features/goals/domain/goals_repository_targets.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_use_case_calculations.dart';

/// Time window options for the You > Progress dashboard.
enum ProgressRange {
  fourWeeks('4W', 'LAST 4 WEEKS'),
  twelveWeeks('12W', 'LAST 12 WEEKS'),
  yearToDate('YTD', 'YEAR TO DATE'),
  allTime('ALL', 'ALL TIME');

  const ProgressRange(this.shortLabel, this.title);

  final String shortLabel;
  final String title;
}

/// Aggregated training metrics for a selected [ProgressRange].
class ProgressSummary {
  const ProgressSummary({
    required this.totalDistanceM,
    required this.previousDistanceM,
    required this.distanceDeltaPct,
    required this.runCount,
    required this.walkCount,
    required this.totalDurationS,
    required this.avgPaceSPerKm,
    required this.totalElevationM,
    required this.longestDistanceM,
    required this.weeklyStreak,
    required this.activeDays,
  });

  final double totalDistanceM;
  final double previousDistanceM;
  final double? distanceDeltaPct;
  final int runCount;
  final int walkCount;
  final int totalDurationS;
  final double? avgPaceSPerKm;
  final double totalElevationM;
  final double longestDistanceM;
  final int weeklyStreak;
  final int activeDays;

  int get totalActivities => runCount + walkCount;
}

/// Single week bucket for the 12-week volume chart.
class WeeklyVolumeBucket {
  const WeeklyVolumeBucket({
    required this.weekStart,
    required this.distanceM,
    required this.durationS,
    required this.activityCount,
    required this.elevationM,
    required this.avgPaceSPerKm,
  });

  final DateTime weekStart;
  final double distanceM;
  final int durationS;
  final int activityCount;
  final double elevationM;
  final double? avgPaceSPerKm;
}

/// Single run data point for the pace progression chart.
class PaceTrendPoint {
  const PaceTrendPoint({
    required this.date,
    required this.paceSPerKm,
    required this.distanceM,
  });

  final DateTime date;
  final double paceSPerKm;
  final double distanceM;
}

/// Current calendar month progress against the user's monthly goal.
class MonthlyGoalProgress {
  const MonthlyGoalProgress({
    required this.metric,
    required this.target,
    required this.current,
    required this.progressFraction,
    required this.remaining,
    required this.daysLeftInMonth,
  });

  final String metric;
  final double target;
  final double current;
  final double progressFraction;
  final double remaining;
  final int daysLeftInMonth;
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime _startOfWeek(DateTime d) {
  final day = _dateOnly(d);
  return day.subtract(Duration(days: day.weekday - 1));
}

({DateTime? start, DateTime? prevStart, DateTime? prevEnd}) _windowBounds(
  ProgressRange range,
  DateTime now,
) {
  final today = _dateOnly(now);
  final tomorrow = today.add(const Duration(days: 1));
  switch (range) {
    case ProgressRange.fourWeeks:
      final start = _startOfWeek(today).subtract(const Duration(days: 21));
      final prevStart = start.subtract(const Duration(days: 28));
      return (start: start, prevStart: prevStart, prevEnd: start);
    case ProgressRange.twelveWeeks:
      final start = _startOfWeek(today).subtract(const Duration(days: 77));
      final prevStart = start.subtract(const Duration(days: 84));
      return (start: start, prevStart: prevStart, prevEnd: start);
    case ProgressRange.yearToDate:
      final start = DateTime(today.year, 1, 1);
      final prevStart = DateTime(today.year - 1, 1, 1);
      final elapsed = tomorrow.difference(start);
      final prevEnd = prevStart.add(elapsed);
      return (start: start, prevStart: prevStart, prevEnd: prevEnd);
    case ProgressRange.allTime:
      return (start: null, prevStart: null, prevEnd: null);
  }
}

/// Computes aggregated training metrics for [range] ending at [now].
ProgressSummary computeProgressSummary(
  Iterable<RunIsar> runs,
  ProgressRange range,
  DateTime now,
) {
  final bounds = _windowBounds(range, now);
  final today = _dateOnly(now);
  final tomorrow = today.add(const Duration(days: 1));

  double totalDistanceM = 0;
  double previousDistanceM = 0;
  int runCount = 0;
  int walkCount = 0;
  int totalDurationS = 0;
  double paceDistanceM = 0;
  int paceDurationS = 0;
  double totalElevationM = 0;
  double longestDistanceM = 0;
  final activeDayKeys = <DateTime>{};

  for (final run in runs) {
    final startTime = run.startTime;
    if (startTime == null) continue;
    final day = _dateOnly(startTime);

    final inCurrent =
        (bounds.start == null || !day.isBefore(bounds.start!)) &&
        day.isBefore(tomorrow);

    if (inCurrent) {
      final dist = run.distanceM ?? 0;
      final dur = run.durationS ?? 0;
      final elev = run.elevationGainM ?? 0;
      totalDistanceM += dist;
      totalDurationS += dur;
      totalElevationM += elev;
      if (dist > longestDistanceM) longestDistanceM = dist;
      if (run.activityType == 'walk') {
        walkCount++;
      } else {
        runCount++;
      }
      if (TrackingCalcs.canCalculatePace(dist) && dur > 0) {
        paceDistanceM += dist;
        paceDurationS += dur;
      }
      activeDayKeys.add(day);
    } else if (bounds.prevStart != null &&
        bounds.prevEnd != null &&
        !day.isBefore(bounds.prevStart!) &&
        day.isBefore(bounds.prevEnd!)) {
      previousDistanceM += run.distanceM ?? 0;
    }
  }

  double? distanceDeltaPct;
  if (bounds.prevStart != null && previousDistanceM > 0) {
    distanceDeltaPct =
        ((totalDistanceM - previousDistanceM) / previousDistanceM) * 100;
  }

  final avgPaceSPerKm = (paceDistanceM > 0 && paceDurationS > 0)
      ? paceDurationS / (paceDistanceM / 1000)
      : null;

  return ProgressSummary(
    totalDistanceM: totalDistanceM,
    previousDistanceM: previousDistanceM,
    distanceDeltaPct: distanceDeltaPct,
    runCount: runCount,
    walkCount: walkCount,
    totalDurationS: totalDurationS,
    avgPaceSPerKm: avgPaceSPerKm,
    totalElevationM: totalElevationM,
    longestDistanceM: longestDistanceM,
    weeklyStreak: computeWeeklyStreak(runs, now),
    activeDays: activeDayKeys.length,
  );
}

/// Counts consecutive calendar weeks (ending at the current or previous week)
/// that contain at least one recorded activity.
int computeWeeklyStreak(Iterable<RunIsar> runs, DateTime now) {
  final activeWeeks = <DateTime>{};
  for (final run in runs) {
    final start = run.startTime;
    if (start != null) {
      activeWeeks.add(_startOfWeek(start));
    }
  }
  if (activeWeeks.isEmpty) return 0;

  var cursor = _startOfWeek(now);
  if (!activeWeeks.contains(cursor)) {
    cursor = cursor.subtract(const Duration(days: 7));
    if (!activeWeeks.contains(cursor)) return 0;
  }

  var streak = 0;
  while (activeWeeks.contains(cursor)) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 7));
  }
  return streak;
}

/// Groups activities into [weekCount] chronological weekly buckets ending on
/// the week of [now].
List<WeeklyVolumeBucket> computeWeeklyBuckets(
  Iterable<RunIsar> runs,
  DateTime now, {
  int weekCount = 12,
}) {
  final currentWeekStart = _startOfWeek(now);
  final firstWeekStart = currentWeekStart.subtract(
    Duration(days: 7 * (weekCount - 1)),
  );
  final firstUtc = DateTime.utc(
    firstWeekStart.year,
    firstWeekStart.month,
    firstWeekStart.day,
  );

  final dists = List<double>.filled(weekCount, 0);
  final durs = List<int>.filled(weekCount, 0);
  final counts = List<int>.filled(weekCount, 0);
  final elevs = List<double>.filled(weekCount, 0);
  final paceDists = List<double>.filled(weekCount, 0);
  final paceDurs = List<int>.filled(weekCount, 0);

  for (final run in runs) {
    final start = run.startTime;
    if (start == null) continue;
    final dayUtc = DateTime.utc(start.year, start.month, start.day);
    final diffDays = dayUtc.difference(firstUtc).inDays;
    if (diffDays < 0 || diffDays >= weekCount * 7) continue;

    final idx = diffDays ~/ 7;
    final dist = run.distanceM ?? 0;
    final dur = run.durationS ?? 0;
    dists[idx] += dist;
    durs[idx] += dur;
    counts[idx]++;
    elevs[idx] += run.elevationGainM ?? 0;
    if (TrackingCalcs.canCalculatePace(dist) && dur > 0) {
      paceDists[idx] += dist;
      paceDurs[idx] += dur;
    }
  }

  return List.generate(weekCount, (i) {
    final weekStart = firstWeekStart.add(Duration(days: i * 7));
    final pace = (paceDists[i] > 0 && paceDurs[i] > 0)
        ? paceDurs[i] / (paceDists[i] / 1000)
        : null;
    return WeeklyVolumeBucket(
      weekStart: weekStart,
      distanceM: dists[i],
      durationS: durs[i],
      activityCount: counts[i],
      elevationM: elevs[i],
      avgPaceSPerKm: pace,
    );
  });
}

/// Extracts chronological running pace points within [range] (up to [maxPoints]).
List<PaceTrendPoint> computePaceTrend(
  Iterable<RunIsar> runs,
  ProgressRange range,
  DateTime now, {
  int maxPoints = 20,
}) {
  final bounds = _windowBounds(range, now);
  final today = _dateOnly(now);
  final tomorrow = today.add(const Duration(days: 1));

  final points = <PaceTrendPoint>[];
  for (final run in runs) {
    if (run.activityType == 'walk') continue;
    final start = run.startTime;
    if (start == null) continue;
    final day = _dateOnly(start);
    if (bounds.start != null && day.isBefore(bounds.start!)) continue;
    if (!day.isBefore(tomorrow)) continue;

    final dist = run.distanceM ?? 0;
    final dur = run.durationS ?? 0;
    if (!TrackingCalcs.canCalculatePace(dist) || dur <= 0) continue;

    final pace = dur / (dist / 1000);
    // Filter extreme GPS outliers (faster than 2:00/km or slower than 20:00/km)
    if (pace < 120 || pace > 1200) continue;

    points.add(
      PaceTrendPoint(date: start, paceSPerKm: pace, distanceM: dist),
    );
  }

  points.sort((a, b) => a.date.compareTo(b.date));
  if (points.length > maxPoints) {
    return points.sublist(points.length - maxPoints);
  }
  return points;
}

/// Computes current calendar month progress toward [goals.monthlyGoalTarget].
MonthlyGoalProgress computeMonthlyGoalProgress(
  Iterable<RunIsar> runs,
  Goals goals,
  DateTime now, {
  required bool useMiles,
}) {
  final normalized = goals.normalizeLegacyMonthlyGoal();
  final monthStart = DateTime(now.year, now.month, 1);
  final nextMonth = DateTime(now.year, now.month + 1, 1);
  final daysInMonth = nextMonth.difference(monthStart).inDays;
  final daysLeft = (daysInMonth - now.day).clamp(0, daysInMonth);

  double current = 0;
  for (final run in runs) {
    final start = run.startTime;
    if (start == null) continue;
    if (start.year == now.year && start.month == now.month) {
      switch (normalized.monthlyGoalMetric) {
        case 'runs':
          current += 1;
        case 'duration':
          current += (run.durationS ?? 0) / 60;
        case 'distance':
        default:
          current += (run.distanceM ?? 0) / (useMiles ? 1609.34 : 1000);
      }
    }
  }

  final target = normalized.monthlyGoalTarget > 0
      ? normalized.monthlyGoalTarget
      : 1.0;
  final fraction = (current / target).clamp(0.0, 1.0);
  final remaining = (target - current).clamp(0.0, target);

  return MonthlyGoalProgress(
    metric: normalized.monthlyGoalMetric,
    target: target,
    current: current,
    progressFraction: fraction,
    remaining: remaining,
    daysLeftInMonth: daysLeft,
  );
}
