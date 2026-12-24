import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../goals/domain/goals_repository_targets.dart';
import '../../goals/domain/goals_use_case_calculate_progress.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../../run_tracking/domain/run_tracking_use_case_calculations.dart';
import '../../shoes/data/models/shoe_isar.dart';
import '../../stats/data/models/personal_record_isar.dart';
import '../domain/activity_evidence.dart';
import '../domain/local_mcp_server.dart';
import '../domain/pace_forecast.dart';

/// Builds the allowlisted, read-only Isar-backed [LocalMcpServer] used by the
/// on-device AI coach to query verified Trailhead activity data.
LocalMcpServer createLocalMcpServer({
  required Isar isar,
  required GoalsRepository goals,
  required GoalProgressRepository progress,
  required SharedPreferences prefs,
  DateTime Function()? clock,
}) {
  DateTime now() => (clock ?? DateTime.now)();

  bool isReadableStatus(RunIsar run) =>
      run.status == 'completed' || run.status == null;

  bool isValidActivity(RunIsar run, DateTime reference) {
    final distance = run.distanceM;
    final duration = run.durationS;
    final start = run.startTime;
    return isReadableStatus(run) &&
        start != null &&
        !start.isAfter(reference) &&
        distance != null &&
        distance.isFinite &&
        TrackingCalcs.canCalculatePace(distance) &&
        duration != null &&
        duration > 0 &&
        (duration * 1000 / distance).isFinite;
  }

  String? normalizeType(dynamic raw) {
    if (raw is! String) return null;
    final value = raw.trim().toLowerCase();
    if (value == 'run' || value == 'walk') return value;
    return null;
  }

  int clampLimit(dynamic raw, {int fallback = 5}) {
    final parsed = raw is num
        ? raw.toInt()
        : raw is String
        ? int.tryParse(raw.trim())
        : null;
    if (parsed == null) return fallback;
    return parsed.clamp(1, 20);
  }

  String formatDate(DateTime dt) =>
      dt.toLocal().toIso8601String().substring(0, 10);

  String formatDurationCompact(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds ~/ 60) % 60;
    final secs = seconds % 60;
    final paddedSecs = secs.toString().padLeft(2, '0');
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m ${paddedSecs}s';
    }
    return '${minutes}m ${paddedSecs}s';
  }

  String formatPace(double secondsPerKm) =>
      '${ActivityEvidence.clock(secondsPerKm.round())}/km';

  double paceOf(RunIsar run) => run.durationS! * 1000 / run.distanceM!;

  double roundKm(double meters) =>
      double.parse((meters / 1000).toStringAsFixed(2));

  Map<String, dynamic> toActivityMap(RunIsar run) {
    final distanceKm = roundKm(run.distanceM!);
    final durationS = run.durationS!;
    final pace = formatPace(paceOf(run));
    return {
      'date': formatDate(run.startTime!),
      'type': (run.activityType ?? 'run') == 'walk' ? 'walk' : 'run',
      'distance_km': distanceKm,
      'duration': formatDurationCompact(durationS),
      'pace': pace,
    };
  }

  String toActivityLine(Map<String, dynamic> item) =>
      '${item['date']} · ${item['type']} · ${(item['distance_km'] as double).toStringAsFixed(2)} km · ${item['duration']} · ${item['pace']}';

  Future<List<RunIsar>> loadValidRuns({
    DateTime? since,
    String? type,
    int queryLimit = 500,
    DateTime? reference,
  }) async {
    final ref = reference ?? now();
    final raw = since != null
        ? await isar.runIsars
              .where(sort: Sort.desc)
              .startTimeBetween(since, ref)
              .filter()
              .statusEqualTo('completed')
              .or()
              .statusIsNull()
              .limit(queryLimit)
              .findAll()
        : await isar.runIsars
              .where(sort: Sort.desc)
              .anyStartTime()
              .filter()
              .statusEqualTo('completed')
              .or()
              .statusIsNull()
              .limit(queryLimit)
              .findAll();

    final seen = <String>{};
    final result = <RunIsar>[];
    for (final run in raw) {
      if (!isValidActivity(run, ref)) continue;
      final runType = (run.activityType ?? 'run') == 'walk' ? 'walk' : 'run';
      if (type != null && runType != type) continue;
      if (!seen.add(run.clientRunId ?? 'id:${run.id}')) continue;
      result.add(run);
    }
    result.sort((a, b) => b.startTime!.compareTo(a.startTime!));
    return result;
  }

  Map<String, dynamic> computePeriodBucket(
    List<RunIsar> runs,
    DateTime start,
    DateTime end,
  ) {
    var count = 0;
    var meters = 0.0;
    var seconds = 0;
    for (final run in runs) {
      final t = run.startTime!;
      if (!t.isBefore(start) && t.isBefore(end)) {
        count++;
        meters += run.distanceM!;
        seconds += run.durationS!;
      }
    }
    final pace = (count > 0 && meters > 0)
        ? formatPace(seconds * 1000 / meters)
        : null;
    return {
      'count': count,
      'distance_km': roundKm(meters),
      'duration': formatDurationCompact(seconds),
      'pace': ?pace,
    };
  }

  String formatPeriodLine(
    String label,
    Map<String, dynamic> bucket,
    String? type,
  ) {
    final count = bucket['count'] as int;
    final unit = type ?? 'activity';
    final plural = count == 1
        ? unit
        : unit == 'activity'
        ? 'activities'
        : '${unit}s';
    if (count == 0) return '$label · No completed ${unit == 'activity' ? 'activities' : '${unit}s'}';
    final km = (bucket['distance_km'] as double).toStringAsFixed(2);
    return '$label · $count $plural · $km km · ${bucket['pace']}';
  }

  String formatGoalLine(
    String period,
    String metric,
    double amount,
    double target,
    bool useMiles,
  ) {
    final completion = GoalCompletion(amount, target);
    if (metric == 'distance') {
      final factor = useMiles ? 0.621371 : 1.0;
      final unit = useMiles ? 'mi' : 'km';
      return '$period · ${(amount * factor).toStringAsFixed(1)} of ${(target * factor).toStringAsFixed(1)} $unit · ${completion.percent}%';
    }
    final unit = metric == 'duration' ? 'min' : 'steps';
    return '$period · ${amount.toStringAsFixed(1)} of ${target.toStringAsFixed(1)} $unit · ${completion.percent}%';
  }

  Future<List<ShoeIsar>> safeLoadShoes() async {
    try {
      return await isar.shoeIsars.where().findAll();
    } on IsarError {
      return const [];
    }
  }

  Future<List<PersonalRecordIsar>> safeLoadRecords() async {
    try {
      return await isar.personalRecordIsars.where().findAll();
    } on IsarError {
      return const [];
    }
  }

  String formatRecordValue(String category, double value) {
    if (category == 'longest_run') {
      return '${(value / 1000).toStringAsFixed(2)} km';
    }
    if (category == 'max_elevation') {
      return '${value.round()} m';
    }
    return formatDurationCompact(value.round());
  }

  return LocalMcpServer([
    LocalMcpTool(
      name: 'get_recent_activities',
      description:
          'List recent completed runs or walks (args: limit 1-20, type "run"|"walk").',
      inputSchema: const {
        'type': 'object',
        'properties': {
          'limit': {'type': 'integer', 'minimum': 1, 'maximum': 20},
          'type': {'type': 'string', 'enum': ['run', 'walk']},
        },
      },
      handler: (args) async {
        final limit = clampLimit(args['limit'], fallback: 5);
        final type = normalizeType(args['type']);
        final ref = now();
        final raw = await isar.runIsars
            .where(sort: Sort.desc)
            .anyStartTime()
            .filter()
            .statusEqualTo('completed')
            .or()
            .statusIsNull()
            .limit(100)
            .findAll();
        final seen = <String>{};
        final runs = <RunIsar>[];
        for (final run in raw) {
          final start = run.startTime;
          final distance = run.distanceM;
          final duration = run.durationS;
          if (!isReadableStatus(run) ||
              start == null ||
              distance == null ||
              !distance.isFinite ||
              !TrackingCalcs.hasMeasuredDistance(distance) ||
              duration == null ||
              duration <= 0) {
            continue;
          }
          if (start.isAfter(ref.add(const Duration(minutes: 5)))) continue;
          final runType =
              (run.activityType ?? 'run') == 'walk' ? 'walk' : 'run';
          if (type != null && runType != type) continue;
          if (!seen.add(run.clientRunId ?? 'id:${run.id}')) continue;
          runs.add(run);
        }
        runs.sort((a, b) => b.startTime!.compareTo(a.startTime!));
        if (runs.isEmpty) {
          final label = type == null ? 'activities' : '${type}s';
          return LocalMcpResult.success(
            toolName: 'get_recent_activities',
            summary: 'No completed $label with distance and duration yet.',
            data: const {'count': 0, 'items': []},
          );
        }
        final items = runs.take(limit).map((run) {
          final canPace = TrackingCalcs.canCalculatePace(run.distanceM!);
          return {
            'date': formatDate(run.startTime!),
            'type': (run.activityType ?? 'run') == 'walk' ? 'walk' : 'run',
            'distance_km': roundKm(run.distanceM!),
            'duration': formatDurationCompact(run.durationS!),
            'pace': canPace ? formatPace(paceOf(run)) : 'N/A',
          };
        }).toList();
        final label = type == null ? 'activities' : '${type}s';
        final summary =
            'Recent $label\n${items.map(toActivityLine).join('\n')}';
        return LocalMcpResult.success(
          toolName: 'get_recent_activities',
          summary: summary,
          data: {'count': items.length, 'items': items},
        );
      },
    ),
    LocalMcpTool(
      name: 'get_weekly_stats',
      description:
          'Compare this week vs last week activity count, km, and pace (args: type "run"|"walk").',
      inputSchema: const {
        'type': 'object',
        'properties': {
          'type': {'type': 'string', 'enum': ['run', 'walk']},
        },
      },
      handler: (args) async {
        final ref = now();
        final type = normalizeType(args['type']);
        final monday = DateTime(ref.year, ref.month, ref.day - ref.weekday + 1);
        final lastMonday = DateTime(monday.year, monday.month, monday.day - 7);
        final tomorrow = DateTime(ref.year, ref.month, ref.day + 1);
        final runs = await loadValidRuns(
          since: lastMonday,
          type: type,
          reference: ref,
        );
        final current = computePeriodBucket(runs, monday, tomorrow);
        final prior = computePeriodBucket(runs, lastMonday, monday);
        final summary = [
          formatPeriodLine('This week', current, type),
          formatPeriodLine('Last week', prior, type),
        ].join('\n');
        return LocalMcpResult.success(
          toolName: 'get_weekly_stats',
          summary: summary,
          data: {
            'type': ?type,
            'this_week': current,
            'last_week': prior,
          },
        );
      },
    ),
    LocalMcpTool(
      name: 'get_monthly_stats',
      description:
          'Compare this month vs last month activity count, km, and pace (args: type "run"|"walk").',
      inputSchema: const {
        'type': 'object',
        'properties': {
          'type': {'type': 'string', 'enum': ['run', 'walk']},
        },
      },
      handler: (args) async {
        final ref = now();
        final type = normalizeType(args['type']);
        final monthStart = DateTime(ref.year, ref.month);
        final lastMonthStart = DateTime(ref.year, ref.month - 1);
        final tomorrow = DateTime(ref.year, ref.month, ref.day + 1);
        final runs = await loadValidRuns(
          since: lastMonthStart,
          type: type,
          reference: ref,
        );
        final current = computePeriodBucket(runs, monthStart, tomorrow);
        final prior = computePeriodBucket(runs, lastMonthStart, monthStart);
        final summary = [
          formatPeriodLine('This month', current, type),
          formatPeriodLine('Last month', prior, type),
        ].join('\n');
        return LocalMcpResult.success(
          toolName: 'get_monthly_stats',
          summary: summary,
          data: {
            'type': ?type,
            'this_month': current,
            'last_month': prior,
          },
        );
      },
    ),
    LocalMcpTool(
      name: 'get_goal_progress',
      description: 'Return today and this month goal progress.',
      inputSchema: const {'type': 'object', 'properties': {}},
      handler: (_) async {
        final targets = (await goals.load()).normalizeLegacyMonthlyGoal();
        final totals = await progress
            .watch((
              daily: targets.dailyGoalMetric,
              monthly: targets.monthlyGoalMetric,
            ))
            .first;
        final useMiles =
            prefs.getBool('use_miles') ?? prefs.getBool('useMiles') ?? false;
        final dailyPct = GoalCompletion(
          totals.dailyProgress,
          targets.dailyGoalTarget,
        ).percent;
        final monthlyPct = GoalCompletion(
          totals.monthlyProgress,
          targets.monthlyGoalTarget,
        ).percent;
        final summary = [
          formatGoalLine(
            'Today',
            targets.dailyGoalMetric,
            totals.dailyProgress,
            targets.dailyGoalTarget,
            useMiles,
          ),
          formatGoalLine(
            'This month',
            targets.monthlyGoalMetric,
            totals.monthlyProgress,
            targets.monthlyGoalTarget,
            useMiles,
          ),
        ].join('\n');
        return LocalMcpResult.success(
          toolName: 'get_goal_progress',
          summary: summary,
          data: {
            'daily': {
              'metric': targets.dailyGoalMetric,
              'progress': totals.dailyProgress,
              'target': targets.dailyGoalTarget,
              'percent': dailyPct,
            },
            'monthly': {
              'metric': targets.monthlyGoalMetric,
              'progress': totals.monthlyProgress,
              'target': targets.monthlyGoalTarget,
              'percent': monthlyPct,
            },
          },
        );
      },
    ),
    LocalMcpTool(
      name: 'get_personal_records',
      description: 'Return saved or computed personal records.',
      inputSchema: const {'type': 'object', 'properties': {}},
      handler: (_) async {
        final stored = await safeLoadRecords();
        final topByCategory = <String, PersonalRecordIsar>{};
        for (final record in stored) {
          final category = record.category;
          final value = record.value;
          if (category == null || value == null || !value.isFinite) continue;
          final rank = record.rank ?? 1;
          if (rank != 1 && topByCategory.containsKey(category)) continue;
          final existing = topByCategory[category];
          if (existing == null || rank < (existing.rank ?? 99)) {
            topByCategory[category] = record;
          }
        }
        if (topByCategory.isNotEmpty) {
          final items = [
            for (final entry in topByCategory.entries)
              {
                'category': entry.key,
                'value': formatRecordValue(entry.key, entry.value.value!),
                if (entry.value.achievedAt != null)
                  'date': formatDate(entry.value.achievedAt!),
              },
          ];
          final summary = [
            'Personal records',
            for (final item in items)
              '${item['category']} · ${item['value']}${item['date'] != null ? ' · ${item['date']}' : ''}',
          ].join('\n');
          return LocalMcpResult.success(
            toolName: 'get_personal_records',
            summary: summary,
            data: {'source': 'stored', 'items': items},
          );
        }

        final runs = await loadValidRuns(queryLimit: 500);
        if (runs.isEmpty) {
          return const LocalMcpResult.success(
            toolName: 'get_personal_records',
            summary: 'No personal records recorded yet.',
            data: {'source': 'computed', 'items': []},
          );
        }
        final longest = runs.reduce(
          (a, b) => b.distanceM! > a.distanceM! ? b : a,
        );
        final longestDuration = runs.reduce(
          (a, b) => b.durationS! > a.durationS! ? b : a,
        );
        final fastestPace = runs.reduce(
          (a, b) => paceOf(b) < paceOf(a) ? b : a,
        );
        final items = <Map<String, dynamic>>[
          {
            'category': 'longest_distance',
            'value': '${(longest.distanceM! / 1000).toStringAsFixed(2)} km',
            'date': formatDate(longest.startTime!),
          },
          {
            'category': 'longest_duration',
            'value': formatDurationCompact(longestDuration.durationS!),
            'date': formatDate(longestDuration.startTime!),
          },
          {
            'category': 'fastest_pace',
            'value': formatPace(paceOf(fastestPace)),
            'date': formatDate(fastestPace.startTime!),
          },
        ];
        final summary = [
          'Personal records (computed)',
          for (final item in items)
            '${item['category']} · ${item['value']} · ${item['date']}',
        ].join('\n');
        return LocalMcpResult.success(
          toolName: 'get_personal_records',
          summary: summary,
          data: {'source': 'computed', 'items': items},
        );
      },
    ),
    LocalMcpTool(
      name: 'get_shoe_stats',
      description: 'Return total distance logged per shoe.',
      inputSchema: const {
        'type': 'object',
        'properties': {
          'type': {'type': 'string', 'enum': ['run', 'walk']},
        },
      },
      handler: (args) async {
        final type = normalizeType(args['type']);
        final shoes = await safeLoadShoes();
        if (shoes.isEmpty) {
          return const LocalMcpResult.success(
            toolName: 'get_shoe_stats',
            summary: 'No shoes added yet.',
            data: {'items': []},
          );
        }
        final shoeById = {
          for (final shoe in shoes)
            if (shoe.clientShoeId != null) shoe.clientShoeId!: shoe,
        };
        final runs = await loadValidRuns(type: type, queryLimit: 1000);
        final totals = <String, double>{};
        final counts = <String, int>{};
        for (final run in runs) {
          final shoeId = run.clientShoeId;
          if (shoeId != null && shoeById.containsKey(shoeId)) {
            totals[shoeId] = (totals[shoeId] ?? 0) + run.distanceM!;
            counts[shoeId] = (counts[shoeId] ?? 0) + 1;
          }
        }
        if (totals.isEmpty && type == null) {
          for (final shoe in shoes) {
            if (shoe.clientShoeId != null && shoe.distanceM > 0) {
              totals[shoe.clientShoeId!] = shoe.distanceM;
            }
          }
        }
        final ranked = totals.keys.toList()
          ..sort((a, b) => totals[b]!.compareTo(totals[a]!));
        if (ranked.isEmpty) {
          return const LocalMcpResult.success(
            toolName: 'get_shoe_stats',
            summary: 'No shoes linked to completed activities yet.',
            data: {'items': []},
          );
        }
        final items = [
          for (final id in ranked.take(10))
            {
              'name': shoeById[id]?.name ?? 'Unnamed shoe',
              'distance_km': roundKm(totals[id]!),
              if (counts[id] != null) 'activities': counts[id],
              'active': shoeById[id]?.isActive ?? true,
            },
        ];
        final summary = [
          'Distance by shoe',
          for (final item in items)
            '${item['name']} · ${(item['distance_km'] as double).toStringAsFixed(2)} km',
        ].join('\n');
        return LocalMcpResult.success(
          toolName: 'get_shoe_stats',
          summary: summary,
          data: {'items': items},
        );
      },
    ),
    LocalMcpTool(
      name: 'get_longest_activities',
      description:
          'Return the longest completed runs or walks (args: limit 1-20, type "run"|"walk").',
      inputSchema: const {
        'type': 'object',
        'properties': {
          'limit': {'type': 'integer', 'minimum': 1, 'maximum': 20},
          'type': {'type': 'string', 'enum': ['run', 'walk']},
        },
      },
      handler: (args) async {
        final limit = clampLimit(args['limit'], fallback: 3);
        final type = normalizeType(args['type']);
        final runs = await loadValidRuns(type: type, queryLimit: 500);
        if (runs.isEmpty) {
          final label = type == null ? 'activities' : '${type}s';
          return LocalMcpResult.success(
            toolName: 'get_longest_activities',
            summary: 'No completed $label with distance and duration yet.',
            data: const {'count': 0, 'items': []},
          );
        }
        runs.sort((a, b) => b.distanceM!.compareTo(a.distanceM!));
        final items = runs.take(limit).map(toActivityMap).toList();
        final label = type == null ? 'activities' : '${type}s';
        final summary =
            'Longest $label\n${items.map(toActivityLine).join('\n')}';
        return LocalMcpResult.success(
          toolName: 'get_longest_activities',
          summary: summary,
          data: {'count': items.length, 'items': items},
        );
      },
    ),
    LocalMcpTool(
      name: 'get_pace_forecast',
      description:
          'Forecast pace range for the next comparable run or walk (args: type "run"|"walk").',
      inputSchema: const {
        'type': 'object',
        'properties': {
          'type': {'type': 'string', 'enum': ['run', 'walk']},
        },
      },
      handler: (args) async {
        final type = normalizeType(args['type']);
        final runs = await loadValidRuns(type: type, queryLimit: 200);
        final normalized = [
          for (final run in runs)
            run.status == 'completed'
                ? run
                : (RunIsar()
                    ..id = run.id
                    ..clientRunId = run.clientRunId
                    ..activityType = run.activityType ?? 'run'
                    ..status = 'completed'
                    ..startTime = run.startTime
                    ..distanceM = run.distanceM
                    ..durationS = run.durationS),
        ];
        final forecast = PaceForecast.evaluate(normalized);
        final summary = PaceForecast.forecast(normalized);
        return LocalMcpResult.success(
          toolName: 'get_pace_forecast',
          summary: summary,
          data: {
            'available': forecast.isAvailable,
            'sample_count': forecast.sampleCount,
            if (forecast.lowSecondsPerKm != null)
              'low_pace': formatPace(forecast.lowSecondsPerKm!.toDouble()),
            if (forecast.highSecondsPerKm != null)
              'high_pace': formatPace(forecast.highSecondsPerKm!.toDouble()),
          },
        );
      },
    ),
  ]);
}
