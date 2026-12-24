import '../../run_tracking/data/models/run_isar.dart';
import 'activity_evidence.dart';
import 'training_plan.dart';

List<RunIsar> usableActivities(
  Iterable<RunIsar> source,
  DateTime from,
  DateTime until,
  String type,
) {
  final seen = <String>{};
  final rows = source.where((r) {
    final date = r.startTime;
    if (date == null ||
        date.isBefore(from) ||
        !date.isBefore(until) ||
        !ActivityEvidence.valid(r) ||
        !['run', 'walk'].contains(r.activityType)) {
      return false;
    }
    if (type != 'Run / walk' && r.activityType != type.toLowerCase()) {
      return false;
    }
    final id = r.clientRunId;
    return id == null || id.isEmpty || seen.add(id);
  }).toList();
  rows.sort((a, b) => b.startTime!.compareTo(a.startTime!));
  return rows;
}

class PeriodStats {
  PeriodStats(this.rows);
  final List<RunIsar> rows;
  int get activeDays =>
      rows.map((r) => dayKey(r.startTime!.toLocal())).toSet().length;
  double get metres => rows.fold<double>(0, (v, r) => v + r.distanceM!);
  int get seconds => rows.fold<int>(0, (v, r) => v + r.durationS!);
  String get distance => '${(metres / 1000).toStringAsFixed(2)} km';
  String get pace => rows.isEmpty
      ? '—'
      : '${ActivityEvidence.clock((seconds * 1000 / metres).round())}/km';
}

class TrainingReport {
  final DateTime from, until;
  final PeriodStats current, previous;
  TrainingReport._(this.from, this.until, this.current, this.previous);
  factory TrainingReport(
    Iterable<RunIsar> rows,
    DateTime now,
    String type, {
    required bool monthly,
  }) {
    final end = monthly
        ? DateTime(now.year, now.month)
        : day(now, 1 - now.weekday);
    final start = monthly ? DateTime(end.year, end.month - 1) : day(end, -7);
    final prior = monthly ? DateTime(end.year, end.month - 2) : day(end, -14);
    final valid = usableActivities(rows, prior, end, type);
    return TrainingReport._(
      start,
      end,
      PeriodStats(valid.where((r) => !r.startTime!.isBefore(start)).toList()),
      PeriodStats(valid.where((r) => r.startTime!.isBefore(start)).toList()),
    );
  }
  String? get workload {
    if (previous.rows.length < 3 || current.rows.isEmpty) return null;
    final durations = previous.rows.map((r) => r.durationS!).toList()..sort();
    final middle = durations.length ~/ 2;
    final median =
        (durations[middle] + durations[(durations.length - 1) ~/ 2]) / 2;
    final change = ((current.seconds / previous.seconds - 1) * 100).round();
    final longer = current.rows.where((r) => r.durationS! >= median * 2).length;
    return [
      'Recorded time · ${(current.seconds / 60).round()} min vs ${(previous.seconds / 60).round()} min (${change > 0 ? "+" : ""}$change%).',
      if (longer > 0)
        'Sessions at least twice the previous median of ${(median / 60).toStringAsFixed(1)} min: $longer. Review their effort and energy entries in your journal.',
    ].join('\n');
  }

  String get observation {
    if (current.rows.isEmpty) return 'No qualifying activities in this period.';
    if (previous.rows.isEmpty) {
      return 'No earlier period available for comparison.';
    }
    final delta = current.activeDays - previous.activeDays;
    if (delta == 0) {
      return 'The same number of active days as the previous period.';
    }
    return '${delta.abs()} ${delta > 0 ? "more" : "fewer"} active ${delta.abs() == 1 ? "day" : "days"} than the previous period.';
  }
}

class PlanReview {
  final String? reason;
  final Set<String> matches;
  PlanReview(this.reason, this.matches);
  String? suggestedRest(TrainingPlan plan, DateTime now) {
    if (reason == null || plan.paused || plan.sessions.length <= 1) return null;
    final upcoming =
        plan.sessions.keys
            .where(
              (k) => k.compareTo(dayKey(now)) > 0 && plan.sessions[k] == false,
            )
            .toList()
          ..sort();
    return upcoming.firstOrNull;
  }

  TrainingPlan acceptRest(TrainingPlan plan, DateTime now, String key) {
    if (suggestedRest(plan, now) != key) {
      throw StateError('Review the updated schedule');
    }
    return plan.revise(dates: Map.of(plan.sessions)..remove(key));
  }

  static Future<PlanReview> build(
    TrainingPlan plan,
    List<RunIsar> rows,
    DateTime now,
    Future<Map<String, dynamic>> Function(String) journal,
  ) async {
    final recent = usableActivities(rows, day(now, -27), now, plan.activity);
    final matches = <String>{};
    for (final r in recent) {
      final date = dayKey(r.startTime!.toLocal());
      if (plan.sessions[date] == false && r.durationS! >= plan.minutes * 60) {
        matches.add(date);
      }
    }
    final missed = plan.sessions.entries
        .where(
          (e) =>
              !e.value &&
              !matches.contains(e.key) &&
              e.key.compareTo(dayKey(now)) < 0 &&
              e.key.compareTo(dayKey(day(now, -14))) >= 0,
        )
        .length;
    int hard = 0;
    for (final r
        in recent.where((r) => !r.startTime!.isBefore(day(now, -6))).take(5)) {
      final id = r.clientRunId;
      if (id == null || id.isEmpty) continue;
      final note = await journal(id);
      if (note['discomfort'] == true) {
        return PlanReview(
          'Discomfort logged on ${dayKey(r.startTime!.toLocal())}. Review your schedule before continuing.',
          matches,
        );
      }
      if ([4, 5].contains(note['Effort'])) hard++;
    }
    if (hard >= 2) {
      return PlanReview(
        '$hard recent sessions were rated 4 or 5 for effort. Consider a shorter session or a pause.',
        matches,
      );
    }
    if (missed >= 2) {
      return PlanReview(
        '$missed unconfirmed sessions in the past 14 days. Review the dates or shorten future sessions. No catch-up sessions were added.',
        matches,
      );
    }
    return PlanReview(null, matches);
  }
}
