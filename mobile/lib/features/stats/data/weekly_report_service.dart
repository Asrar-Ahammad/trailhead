import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../domain/stats_use_case_weekly_report.dart';
import 'package:isar/isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'models/weekly_report_model.dart';
import 'models/weekly_report_isar.dart';

typedef _WeekData = ({
  List<WeeklyActivity> activities,
  WeeklyReportIsar report,
  List<WeeklyReportModel> segments,
});

class WeeklyReportService {
  final Isar _isar;
  WeeklyReportService(this._isar);

  // Only inputs that affect reports are retained, never GPS or AI data.
  Map<IsoWeek, _WeekData> _previous = {};

  Future<List<WeeklyReportModel>> loadReports() => _isar.writeTxn(() async {
    final groups = await _groups();
    final saved = await _isar.weeklyReportIsars.where().findAll();
    final existing = {
      for (final row in saved) (year: row.year, number: row.weekNumber): row,
    };
    final stale = saved.map((row) => row.id).toSet();
    final changed = <WeeklyReportIsar>[];
    final next = <IsoWeek, _WeekData>{};
    final result = <WeeklyReportModel>[];
    for (final MapEntry(key: week, value: activities) in groups.entries) {
      final prior = _previous[week];
      final data = prior != null && listEquals(prior.activities, activities)
          ? prior
          : (
              activities: activities,
              report: _report(week, activities),
              segments: _segments(week, activities),
            );
      next[week] = data;
      result.addAll(data.segments);
      final row = existing[week];
      if (row != null) {
        stale.remove(row.id);
        if (_values(row) == _values(data.report)) continue;
      }
      changed.add(data.report..id = row?.id ?? Isar.autoIncrement);
    }
    if (stale.isNotEmpty) {
      await _isar.weeklyReportIsars.deleteAll(stale.toList());
    }
    if (changed.isNotEmpty) await _isar.weeklyReportIsars.putAll(changed);
    _previous = next;
    result.sort((a, b) => b.startDate.compareTo(a.startDate));
    return result;
  });

  // Compare the persisted values too: a backup may have replaced the rows.
  static Record _values(WeeklyReportIsar row) => (
    row.startDate,
    row.endDate,
    row.totalDistanceM,
    row.totalDurationS,
    row.totalCalories,
    row.totalSteps,
    row.runCount,
    row.walkCount,
    row.avgPaceSPerKm,
    row.avgCadenceSpm,
    row.avgStrideLengthM,
    row.dailyStatsJson,
  );

  Future<Map<IsoWeek, List<WeeklyActivity>>> _groups() async {
    final runs = await _isar.runIsars
        .filter()
        .statusEqualTo('completed')
        .findAll();
    final groups = <IsoWeek, List<WeeklyActivity>>{};
    for (final run in runs) {
      final date = run.startTime;
      if (date == null) continue;
      groups.putIfAbsent(isoWeekFor(date), () => []).add((
        start: date,
        distance: run.distanceM ?? 0,
        duration: run.durationS ?? 0,
        calories: run.caloriesKcal ?? 0,
        steps: run.stepCount ?? 0,
        walk: run.activityType == 'walk',
        pace: run.avgPaceSPerKm ?? 0,
        cadence: run.avgCadenceSpm ?? 0,
        stride: run.avgStrideLengthM ?? 0,
      ));
    }
    return groups;
  }

  Future<void> generateWeeklyReports() async {
    await loadReports();
  }

  Future<List<WeeklyReportModel>> getMonthSplitReports() async {
    final groups = await _groups();
    return [
      for (final entry in groups.entries) ..._segments(entry.key, entry.value),
    ]..sort((a, b) => b.startDate.compareTo(a.startDate));
  }

  static WeeklyReportIsar _report(
    IsoWeek week,
    List<WeeklyActivity> activities,
  ) {
    final totals = WeeklyTotals(activities);
    final start = startOfIsoWeek(week);
    return WeeklyReportIsar()
      ..year = week.year
      ..weekNumber = week.number
      ..startDate = start
      ..endDate = DateTime(
        start.year,
        start.month,
        start.day + 7,
      ).subtract(const Duration(seconds: 1))
      ..totalDistanceM = totals.distance
      ..totalDurationS = totals.duration
      ..totalCalories = totals.calories
      ..totalSteps = totals.steps
      ..runCount = totals.count - totals.walks
      ..walkCount = totals.walks
      ..avgPaceSPerKm = totals.pace
      ..avgCadenceSpm = totals.cadence
      ..avgStrideLengthM = totals.stride
      ..dailyStatsJson = jsonEncode(
        activities
            .map(
              (run) => {
                'day': run.start.weekday,
                'avgPace': run.pace,
                'avgCadence': run.cadence,
              },
            )
            .toList(),
      );
  }

  /// Split ISO weeks at calendar month boundaries for the display.
  static List<WeeklyReportModel> _segments(
    IsoWeek week,
    List<WeeklyActivity> rows,
  ) {
    final groups = <({int year, int month}), List<WeeklyActivity>>{};
    for (final row in rows) {
      final date = row.start;
      groups
          .putIfAbsent((year: date.year, month: date.month), () => [])
          .add(row);
    }
    final result = <WeeklyReportModel>[];
    for (final entry in groups.entries) {
      final (:year, :month) = entry.key;
      final activities = entry.value;
      final totals = WeeklyTotals(activities);

      final weekStart = startOfIsoWeek(week);
      final weekEnd = DateTime(
        weekStart.year,
        weekStart.month,
        weekStart.day + 6,
      );
      final monthStart = DateTime(year, month, 1);
      final monthEnd = DateTime(year, month + 1, 0);

      final segmentStart = weekStart.isBefore(monthStart)
          ? monthStart
          : weekStart;
      final segmentEndDay = weekEnd.isAfter(monthEnd) ? monthEnd : weekEnd;
      final segmentEnd = DateTime(
        segmentEndDay.year,
        segmentEndDay.month,
        segmentEndDay.day,
        23,
        59,
        59,
      );

      result.add(
        WeeklyReportModel(
          id: '${week.year}_${week.number}_$month',
          year: year,
          weekNumber: week.number,
          startDate: segmentStart,
          endDate: segmentEnd,
          totalDistanceM: totals.distance,
          totalDurationS: totals.duration,
          totalCalories: totals.calories,
          totalSteps: totals.steps,
          runCount: totals.count - totals.walks,
          walkCount: totals.walks,
          avgPaceSPerKm: totals.pace,
          avgCadenceSpm: totals.cadence,
          avgStrideLengthM: totals.stride,
          dailyStats: activities
              .map(
                (run) => DailyStat(
                  day: run.start.weekday,
                  avgPace: run.pace,
                  avgCadence: run.cadence,
                ),
              )
              .toList(),
        ),
      );
    }

    return result;
  }

  Future<List<WeeklyReportModel>> getWeeklyReportsHistory() async {
    final reports = await _isar.weeklyReportIsars
        .where()
        .sortByYearDesc()
        .thenByWeekNumberDesc()
        .findAll();
    return reports.map((r) {
      final List<dynamic> statsList = r.dailyStatsJson != null
          ? jsonDecode(r.dailyStatsJson!)
          : [];
      return WeeklyReportModel(
        id: r.id.toString(),
        year: r.year ?? 0,
        weekNumber: r.weekNumber ?? 0,
        startDate: r.startDate ?? DateTime.now(),
        endDate: r.endDate ?? DateTime.now(),
        totalDistanceM: r.totalDistanceM ?? 0.0,
        totalDurationS: r.totalDurationS ?? 0,
        totalCalories: r.totalCalories ?? 0.0,
        totalSteps: r.totalSteps ?? 0,
        runCount: r.runCount ?? 0,
        walkCount: r.walkCount ?? 0,
        avgPaceSPerKm: r.avgPaceSPerKm ?? 0.0,
        avgCadenceSpm: r.avgCadenceSpm ?? 0.0,
        avgStrideLengthM: r.avgStrideLengthM ?? 0.0,
        dailyStats: statsList
            .map((e) => DailyStat.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
    }).toList();
  }
}
