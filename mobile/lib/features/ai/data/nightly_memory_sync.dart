import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../goals/data/models/goal_isar.dart';
import '../../run_tracking/data/models/daily_steps_isar.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../../shoes/data/models/shoe_isar.dart';
import '../../stats/data/models/personal_record_isar.dart';
import '../domain/user_memory_snapshot.dart';
import 'coach_memory.dart';
import 'plan_store.dart';
import 'training_journal.dart';

/// Compiles and persists a compact, privacy-safe user memory snapshot
/// entirely on-device inside [FlutterSecureStorage] after each completed
/// activity or restore.
class NightlyMemorySync {
  NightlyMemorySync({
    required this.isar,
    required this.prefs,
    required this.memory,
    FlutterSecureStorage? vault,
    TrainingJournal? journal,
    PlanStore? planStore,
    this.tracking,
  }) : vault = vault ?? const FlutterSecureStorage(),
       journal = journal ?? const TrainingJournal(),
       planStore = planStore ?? const PlanStore();

  final Isar isar;
  final SharedPreferences prefs;
  final CoachMemory memory;
  final FlutterSecureStorage vault;
  final TrainingJournal journal;
  final PlanStore planStore;
  final bool Function()? tracking;

  static const String enabledKey = 'ai_memory_nightly_enabled';
  static const String lastAtKey = 'ai_memory_nightly_last_at';
  static const String _includeRecentActivitiesKey =
      'ai_memory_nightly_include_recent';
  static const String vaultKey = 'trailhead.memory.v2.nightly_snapshot';

  static String _dateKeyFor(DateTime local) {
    final d = local.toLocal();
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '$y-$m-$day';
  }

  bool get enabled => prefs.getBool(enabledKey) ?? true;

  bool get includeRecentActivities =>
      prefs.getBool(_includeRecentActivitiesKey) ?? false;

  Future<void> setIncludeRecentActivities(bool value) async {
    await prefs.setBool(_includeRecentActivitiesKey, value);
  }

  Future<void> setEnabled(bool value) async {
    await prefs.setBool(enabledKey, value);
  }

  DateTime? get lastUpdatedAt {
    final raw = prefs.getString(lastAtKey);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<UserMemorySnapshot?> loadSnapshot() async {
    try {
      final raw = await vault.read(key: vaultKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return UserMemorySnapshot.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<UserMemorySnapshot> refreshNow({DateTime? now}) async {
    final reference = (now ?? DateTime.now()).toLocal();
    final updatedAtUtc = reference.toUtc();
    final unit = _detectDistanceUnit();

    final profile = _readProfile(reference);
    final runs = await _loadCompletedRuns();
    final dailySteps = await _loadDailyStepsTotal();
    final lifetime = _buildLifetime(runs, dailySteps);
    final recent7d = _buildWindow(runs, reference, days: 7);
    final recent28d = _buildWindow(runs, reference, days: 28);
    final recentActivities = includeRecentActivities
        ? _buildRecentActivities(runs, unit)
        : const <String>[];
    final prs = await _loadPersonalRecords(unit);
    final goals = await _loadGoals();
    final shoes = await _loadShoes(runs, unit);
    final trainingPlan = await _loadTrainingPlanSummary();
    final journalSummary = await _loadJournalSummary();
    final explicitNotes = await _loadExplicitNotes();

    final snapshot = UserMemorySnapshot(
      schemaVersion: UserMemorySnapshot.currentSchemaVersion,
      dateKey: _dateKeyFor(reference),
      updatedAt: updatedAtUtc.toIso8601String(),
      source: UserMemorySnapshot.defaultSource,
      distanceUnit: unit,
      profile: profile,
      lifetime: lifetime,
      recent7d: recent7d,
      recent28d: recent28d,
      personalRecords: prs,
      goals: goals,
      shoes: shoes,
      trainingPlan: trainingPlan,
      journalSummary: journalSummary,
      recentActivities: recentActivities,
      explicitNotes: explicitNotes,
    );

    await vault.write(key: vaultKey, value: jsonEncode(snapshot.toJson()));
    await prefs.setString(lastAtKey, updatedAtUtc.toIso8601String());
    return snapshot;
  }

  Future<void> clear() async {
    await vault.delete(key: vaultKey);
    await prefs.remove(lastAtKey);
  }

  String _detectDistanceUnit() {
    final useMiles =
        prefs.getBool('use_miles') ?? prefs.getBool('useMiles') ?? false;
    return useMiles ? 'mi' : 'km';
  }

  UserMemoryProfile _readProfile(DateTime now) {
    final name = prefs.getString('user_name')?.trim();
    final gender = prefs.getString('user_gender')?.trim();
    final dobRaw = prefs.getString('user_dob');
    int? age;
    if (dobRaw != null && dobRaw.isNotEmpty) {
      final dob = DateTime.tryParse(dobRaw);
      if (dob != null && dob.isBefore(now)) {
        var years = now.year - dob.year;
        if (now.month < dob.month ||
            (now.month == dob.month && now.day < dob.day)) {
          years--;
        }
        if (years > 0 && years < 130) age = years;
      }
    }
    return UserMemoryProfile(
      preferredName: (name != null && name.isNotEmpty) ? name : null,
      age: age,
      gender: (gender != null && gender.isNotEmpty) ? gender : null,
    );
  }

  Future<List<RunIsar>> _loadCompletedRuns() async {
    try {
      final all = await isar.runIsars.where().sortByStartTimeDesc().findAll();
      return all.where((r) {
        final status = r.status?.toLowerCase();
        return status == null || status == 'completed';
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<int> _loadDailyStepsTotal() async {
    try {
      final days = await isar.dailyStepsIsars.where().findAll();
      var total = 0;
      for (final d in days) {
        if (d.steps > 0) total += d.steps;
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  UserMemoryLifetime _buildLifetime(List<RunIsar> runs, int dailySteps) {
    var runCount = 0;
    var walkCount = 0;
    var runDistM = 0.0;
    var walkDistM = 0.0;
    var runDurS = 0;
    var walkDurS = 0;
    var longestRunM = 0.0;
    var longestWalkM = 0.0;
    var activitySteps = 0;

    for (final r in runs) {
      final dist = _safeDist(r.distanceM);
      final dur = r.durationS != null && r.durationS! > 0 ? r.durationS! : 0;
      if (r.stepCount != null && r.stepCount! > 0) {
        activitySteps += r.stepCount!;
      }
      final isWalk = r.activityType?.toLowerCase() == 'walk';
      if (isWalk) {
        walkCount++;
        walkDistM += dist;
        walkDurS += dur;
        if (dist > longestWalkM) longestWalkM = dist;
      } else {
        runCount++;
        runDistM += dist;
        runDurS += dur;
        if (dist > longestRunM) longestRunM = dist;
      }
    }

    return UserMemoryLifetime(
      runCount: runCount,
      walkCount: walkCount,
      runDistanceM: runDistM,
      walkDistanceM: walkDistM,
      runDurationS: runDurS,
      walkDurationS: walkDurS,
      longestRunM: longestRunM,
      longestWalkM: longestWalkM,
      totalSteps: dailySteps > activitySteps ? dailySteps : activitySteps,
    );
  }

  UserMemoryWindow _buildWindow(
    List<RunIsar> runs,
    DateTime now, {
    required int days,
  }) {
    final cutoff = DateTime(now.year, now.month, now.day).subtract(
      Duration(days: days - 1),
    );
    var runCount = 0;
    var walkCount = 0;
    var runDistM = 0.0;
    var walkDistM = 0.0;
    var runDurS = 0;

    for (final r in runs) {
      final started = r.startTime?.toLocal();
      if (started == null || started.isBefore(cutoff)) continue;
      final dist = _safeDist(r.distanceM);
      final dur = r.durationS != null && r.durationS! > 0 ? r.durationS! : 0;
      if (r.activityType?.toLowerCase() == 'walk') {
        walkCount++;
        walkDistM += dist;
      } else {
        runCount++;
        runDistM += dist;
        runDurS += dur;
      }
    }

    double? avgPaceSPerKm;
    if (runDistM >= 50 && runDurS > 0) {
      final pace = runDurS / (runDistM / 1000.0);
      if (pace.isFinite && pace > 0) avgPaceSPerKm = pace;
    }

    return UserMemoryWindow(
      runCount: runCount,
      walkCount: walkCount,
      runDistanceM: runDistM,
      walkDistanceM: walkDistM,
      avgRunPaceSPerKm: avgPaceSPerKm,
    );
  }

  List<String> _buildRecentActivities(List<RunIsar> runs, String unit) {
    final out = <String>[];
    for (final r in runs.take(UserMemorySnapshot.maxRecentActivities)) {
      final date = r.startTime != null
          ? _dateKeyFor(r.startTime!.toLocal())
          : 'unknown';
      final type = r.activityType?.toLowerCase() == 'walk' ? 'walk' : 'run';
      final dist = _formatDist(_safeDist(r.distanceM), unit);
      final dur = _formatDuration(r.durationS ?? 0);
      final pace = _formatPace(r.avgPaceSPerKm, unit);
      out.add('$date $type $dist $dur ($pace)');
    }
    return out;
  }

  Future<List<String>> _loadPersonalRecords(String unit) async {
    try {
      final all = await isar.personalRecordIsars.where().findAll();
      final top = all.where((p) => (p.rank ?? 1) == 1 && p.value != null).toList();
      final out = <String>[];
      for (final pr in top) {
        final val = pr.value!;
        if (!val.isFinite || val <= 0) continue;
        final cat = (pr.category ?? 'pr').trim();
        final formatted = switch (cat) {
          'longest_run' => _formatDist(val, unit),
          'longest_duration' => _formatDuration(val.round()),
          'max_elevation' => '${val.round()}m elev',
          _ => _formatDuration(val.round()),
        };
        out.add('$cat: $formatted');
        if (out.length >= UserMemorySnapshot.maxPersonalRecords) break;
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<List<String>> _loadGoals() async {
    try {
      final goals = await isar.goalIsars.where().findAll();
      if (goals.isNotEmpty) {
        final g = goals.first;
        final out = <String>[];
        if (g.dailyGoalTarget.isFinite && g.dailyGoalTarget > 0) {
          out.add(
            'Daily ${g.dailyGoalMetric}: ${_formatTarget(g.dailyGoalTarget)}',
          );
        }
        if (g.monthlyGoalTarget.isFinite && g.monthlyGoalTarget > 0) {
          out.add(
            'Monthly ${g.monthlyGoalMetric}: ${_formatTarget(g.monthlyGoalTarget)}',
          );
        }
        if (out.isNotEmpty) return out;
      }
    } catch (_) {
      // Fall back to SharedPreferences below.
    }
    final out = <String>[];
    final dailyMetric = prefs.getString('dailyGoalMetric')?.trim();
    final dailyTarget = prefs.getDouble('dailyGoalTarget');
    if (dailyMetric != null &&
        dailyMetric.isNotEmpty &&
        dailyTarget != null &&
        dailyTarget.isFinite &&
        dailyTarget > 0) {
      out.add('Daily $dailyMetric: ${_formatTarget(dailyTarget)}');
    }
    final monthlyMetric = prefs.getString('monthlyGoalMetric')?.trim();
    final monthlyTarget = prefs.getDouble('monthlyGoalTarget');
    if (monthlyMetric != null &&
        monthlyMetric.isNotEmpty &&
        monthlyTarget != null &&
        monthlyTarget.isFinite &&
        monthlyTarget > 0) {
      out.add('Monthly $monthlyMetric: ${_formatTarget(monthlyTarget)}');
    }
    return out;
  }

  Future<List<String>> _loadShoes(List<RunIsar> runs, String unit) async {
    try {
      final totalsByShoeId = <String, double>{};
      for (final run in runs) {
        final shoeId = run.clientShoeId;
        if (shoeId == null || shoeId.isEmpty) continue;
        totalsByShoeId[shoeId] =
            (totalsByShoeId[shoeId] ?? 0.0) + _safeDist(run.distanceM);
      }
      final all = await isar.shoeIsars.where().findAll();
      final active = all.where((s) => s.isActive).toList();
      double distanceFor(ShoeIsar shoe) {
        final id = shoe.clientShoeId;
        if (id != null && id.isNotEmpty) {
          return totalsByShoeId[id] ?? 0.0;
        }
        return _safeDist(shoe.distanceM);
      }

      active.sort((a, b) => distanceFor(b).compareTo(distanceFor(a)));
      final out = <String>[];
      for (final s in active.take(UserMemorySnapshot.maxShoes)) {
        final name = [s.brand, s.name]
            .whereType<String>()
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .join(' ');
        final label = name.isEmpty ? 'Shoe' : name;
        out.add('$label (${_formatDist(distanceFor(s), unit)})');
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  Future<String?> _loadTrainingPlanSummary() async {
    try {
      final plans = await planStore.read();
      if (plans.isEmpty) return null;
      final plan = plans.first;
      final total = plan.sessions.length;
      final done = plan.sessions.values.where((v) => v).length;
      final pct = total > 0 ? ((done / total) * 100).round() : 0;
      final status = plan.paused ? 'paused' : 'active';
      return '${plan.goal} ($status, $pct% complete, $done/$total sessions)';
    } catch (_) {
      return null;
    }
  }

  Future<UserMemoryJournalSummary> _loadJournalSummary() async {
    try {
      final all = await journal.storage.readAll();
      var entryCount = 0;
      var discomfortCount = 0;
      final sums = <String, double>{};
      final counts = <String, int>{};

      for (final entry in all.entries) {
        if (!entry.key.startsWith(TrainingJournal.prefix)) continue;
        try {
          final data = jsonDecode(entry.value);
          if (data is! Map<String, dynamic>) continue;
          entryCount++;
          if (data['discomfort'] == true) discomfortCount++;
          for (final scale in TrainingJournal.scales) {
            final v = data[scale];
            if (v is num && v.isFinite && v >= 1 && v <= 5) {
              sums[scale] = (sums[scale] ?? 0) + v.toDouble();
              counts[scale] = (counts[scale] ?? 0) + 1;
            }
          }
        } catch (_) {
          continue;
        }
      }

      double? avg(String key) {
        final c = counts[key] ?? 0;
        if (c == 0) return null;
        final val = (sums[key] ?? 0) / c;
        return val.isFinite ? val : null;
      }

      return UserMemoryJournalSummary(
        entryCount: entryCount,
        avgEffort: avg('Effort'),
        avgEnergy: avg('Energy'),
        avgMood: avg('Mood'),
        avgSleep: avg('Sleep quality'),
        avgSatisfaction: avg('Satisfaction'),
        discomfortCount: discomfortCount,
      );
    } catch (_) {
      return const UserMemoryJournalSummary();
    }
  }

  Future<Map<String, String>> _loadExplicitNotes() async {
    final notes = <String, String>{};
    final weight = prefs.getDouble('user_weight_kg');
    if (weight != null && weight.isFinite && weight > 0) {
      notes['Body weight'] = '${weight.toStringAsFixed(1)} kg';
    }
    final restDays = prefs.getInt('rest_days_limit');
    if (restDays != null && restDays > 0) {
      notes['Weekly rest days'] = '$restDays';
    }
    if (!memory.enabled) return notes;
    for (var id = 0; id < CoachMemory.categories.length; id++) {
      if (!memory.allowed(id)) continue;
      try {
        final item = await memory.read(id);
        if (item?['userApproved'] != true) continue;
        final value = (item!['value'] as String?)?.trim();
        if (value == null || value.isEmpty) continue;
        notes[CoachMemory.categories[id]] = value;
      } catch (_) {
        continue;
      }
    }
    return notes;
  }

  double _safeDist(double? value) {
    if (value == null || !value.isFinite || value < 0) return 0;
    return value;
  }

  String _formatDist(double meters, String unit) {
    if (unit == 'mi') return '${(meters / 1609.344).toStringAsFixed(1)} mi';
    return '${(meters / 1000.0).toStringAsFixed(1)} km';
  }

  String _formatDuration(int totalSeconds) {
    final s = totalSeconds < 0 ? 0 : totalSeconds;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    if (h > 0) return '${h}h ${m}m';
    if (m > 0) return '${m}m ${sec.toString().padLeft(2, '0')}s';
    return '${sec}s';
  }

  String _formatPace(double? secPerKm, String unit) {
    if (secPerKm == null || !secPerKm.isFinite || secPerKm <= 0) return '--';
    final perUnit = unit == 'mi' ? secPerKm * 1.609344 : secPerKm;
    final rounded = perUnit.round();
    final min = rounded ~/ 60;
    final sec = (rounded % 60).toString().padLeft(2, '0');
    return '$min:$sec/$unit';
  }

  String _formatTarget(double value) {
    if (value == value.roundToDouble()) return value.round().toString();
    return value.toStringAsFixed(1);
  }
}
