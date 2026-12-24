import '../../ai/domain/pace_forecast.dart';
import '../../ai/domain/activity_evidence.dart';
import '../../run_tracking/data/models/run_isar.dart';

/// Pure queries. Inputs are newest first. Periods use local calendar boundaries.
class HistoryAnswers {
  static String km(double m) => '${(m / 1000).toStringAsFixed(2)} km';
  static String date(RunIsar r) =>
      r.startTime!.toLocal().toIso8601String().substring(0, 10);
  static double pace(RunIsar r) => r.durationS! * 1000 / r.distanceM!;
  static String line(RunIsar r) =>
      '${date(r)} · ${km(r.distanceM!)} · ${ActivityEvidence.clock(r.durationS!)} · ${ActivityEvidence.clock(pace(r).round())}/km';
  static String answer(
    String question,
    Iterable<RunIsar> input,
    DateTime now, {
    Map<String, String> shoes = const {},
  }) {
    final q = question.toLowerCase();
    final walk = q.contains('walk');
    final kind = walk ? 'walk' : 'run';
    final seen = <String>{};
    final runs = input
        .where(
          (r) =>
              r.startTime != null &&
              !r.startTime!.isAfter(now) &&
              (r.activityType ?? 'run') == kind &&
              ActivityEvidence.valid(r) &&
              seen.add(r.clientRunId ?? 'id:${r.id}'),
        )
        .toList();
    if(q.contains('predict')||q.contains('forecast')){
      return PaceForecast.forecast(runs);
    }
    final hasExplicitKind = q.contains('walk') || q.contains('run');
    final wantsGeneralActivities =
        q.contains('analy') ||
        q.contains('past') ||
        q.contains('activit') ||
        q.contains('history') ||
        q.contains('summary') ||
        q.contains('overview') ||
        q.contains('workout');
    if (runs.isEmpty && !(!hasExplicitKind && wantsGeneralActivities)) {
      return 'No completed ${kind}s with distance and duration yet.';
    }
    if (q.contains('route')) {
      return 'Route comparisons are unavailable. Try comparing recent $kind times.';
    }
    if (q.contains('shoe')) {
      final totals = <String, double>{};
      for (final r in runs) {
        final id = r.clientShoeId;
        if (id != null && shoes.containsKey(id)) {
          totals[id] = (totals[id] ?? 0) + r.distanceM!;
        }
      }
      final ids = totals.keys.toList()
        ..sort((a, b) => totals[b]!.compareTo(totals[a]!));
      if (ids.isEmpty) return 'No shoes linked to completed ${kind}s.';
      return 'Distance by shoe · ${kind}s\n${ids.take(5).map((id) => "${shoes[id]} · ${km(totals[id]!)}").join("\n")}';
    }
    final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
    final month = DateTime(now.year, now.month);
    String total(DateTime start, DateTime end, String label) {
      final rows = runs.where(
        (r) => !r.startTime!.isBefore(start) && r.startTime!.isBefore(end),
      );
      double metres = 0;
      int seconds = 0, n = 0;
      for (final r in rows) {
        metres += r.distanceM!;
        seconds += r.durationS!;
        n++;
      }
      if (n == 0) return '$label · No completed ${kind}s';
      return '$label · $n ${n == 1 ? kind : "${kind}s"} · ${km(metres)} · ${ActivityEvidence.clock((1000 * seconds / metres).round())}/km';
    }

    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    if (q.contains('month')) {
      final prior = total(
        DateTime(now.year, now.month - 1),
        month,
        'Last month',
      );
      final current = total(month, tomorrow, 'Month to date');
      return q.contains('compare') || q.contains('both')
          ? '$current\n$prior'
          : q.contains('last month')
          ? prior
          : current;
    }
    if (q.contains('week') || q.contains('consisten')) {
      final prior = total(
        DateTime(monday.year, monday.month, monday.day - 7),
        monday,
        'Last week',
      );
      final current = total(monday, tomorrow, 'Week to date');
      return q.contains('consisten') || q.contains('compare')
          ? '$current\n$prior'
          : q.contains('last week')
          ? prior
          : current;
    }
    if (q.contains('longest')) {
      runs.sort((a, b) => b.distanceM!.compareTo(a.distanceM!));
      return 'Longest ${kind}s\n${runs.take(3).map(line).join("\n")}';
    }
    final distance = RegExp(r'\b(\d{1,3}(?:\.\d+)?)\s*k').firstMatch(q);
    if (distance != null ||
        q.contains('five-kilometre') ||
        q.contains('ten kilometre')) {
      final target = distance == null
          ? (q.contains('ten') ? 10000.0 : 5000.0)
          : double.parse(distance.group(1)!) * 1000;
      final matches = runs
          .where((r) => r.distanceM! >= target && r.distanceM! <= target * 1.02)
          .toList();
      if (matches.isEmpty) {
        return 'No complete ${kind}s between ${km(target)} and ${km(target * 1.02)}.';
      }
      final fast = q.contains('fastest') || q.contains('best');
      if (fast) matches.sort((a, b) => pace(a).compareTo(pace(b)));
      return '${fast ? "Fastest average pace" : "Most recent"} · ${km(target)} to ${km(target * 1.02)}\n${line(matches.first)}';
    }
    if (q.contains('improv') || q.contains('trend')) {
      final evidence = ActivityEvidence.build(runs.first, runs.skip(1))!;
      return '${line(runs.first)}\n${evidence.values.containsKey("comparableCount") ? evidence.facts.last : "No comparable prior activity within 20% of this distance in the past 28 days."}';
    }
    final wantsList =
        q.contains('compare') ||
        q.contains('last 5') ||
        q.contains('last five') ||
        q.contains('all') ||
        q.contains('trend') ||
        q.contains('history');
    final wantsPlural =
        q.contains('activities') ||
        q.contains('runs') ||
        q.contains('walks') ||
        q.contains('workouts');
    final wantsSingleLatest =
        !wantsList &&
        !wantsPlural &&
        (q.contains('recent') ||
            q.contains('latest') ||
            q.contains('last activity') ||
            q.contains('last $kind'));
    if (wantsSingleLatest) {
      final pool = hasExplicitKind
          ? runs
          : input
                .where(
                  (r) =>
                      r.startTime != null &&
                      !r.startTime!.isAfter(now) &&
                      ActivityEvidence.valid(r) &&
                      seen.add('single:${r.clientRunId ?? 'id:${r.id}'}'),
                )
                .toList();
      if (pool.isEmpty) {
        return hasExplicitKind
            ? 'No completed ${kind}s with distance and duration yet.'
            : 'No completed activities with distance and duration yet.';
      }
      final top = pool.first;
      final type = (top.activityType ?? 'run') == 'walk' ? 'Walk' : 'Run';
      return 'Most recent $type · ${line(top)}';
    }
    if (q.contains('compare') ||
        q.contains('recent') ||
        q.contains('last five') ||
        q.contains('last 5')) {
      return 'Recent ${kind}s · date, distance, time and pace\n${runs.take(5).map(line).join("\n")}';
    }
    if (wantsGeneralActivities) {
      final pool = hasExplicitKind
          ? runs
          : input
                .where(
                  (r) =>
                      r.startTime != null &&
                      !r.startTime!.isAfter(now) &&
                      ActivityEvidence.valid(r) &&
                      seen.add('all:${r.clientRunId ?? 'id:${r.id}'}'),
                )
                .toList();
      if (pool.isEmpty) {
        return 'No completed activities with distance and duration yet.';
      }
      final label = hasExplicitKind ? '${kind}s' : 'activities';
      return 'Recent $label · date, distance, time and pace\n${pool.take(5).map((r) {
        final type = (r.activityType ?? 'run') == 'walk' ? 'Walk' : 'Run';
        return hasExplicitKind ? line(r) : '$type · ${line(r)}';
      }).join("\n")}';
    }
    return 'Try “Compare my last five runs”, “How far did I walk this month?” or “What was my longest run?”';
  }
}
