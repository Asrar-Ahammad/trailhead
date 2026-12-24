import '../../stats/data/best_effort_cache.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../goals/data/models/goal_isar.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../../run_tracking/data/models/run_point_isar.dart';
import '../../shoes/data/models/shoe_isar.dart';
import '../../run_tracking/data/models/daily_steps_isar.dart';
import '../../stats/data/models/personal_record_isar.dart';
import '../../stats/data/models/weekly_report_isar.dart';
import 'data_management_request_model_restore.dart';
import 'data_management_response_model_restore.dart';

Future<Map<String, dynamic>> _decodeBackup(String path) async =>
    jsonDecode(await File(path).readAsString()) as Map<String, dynamic>;

class DataImportService {
  final Isar isar;
  final SharedPreferences _preferences;

  DataImportService(this.isar, this._preferences);

  // Keep one outer transaction for rollback even when a later page is invalid.
  Future<void> _restoreRows<T>(
    List<dynamic> rows,
    IsarCollection<T> collection,
    T Function(dynamic row) decode,
  ) async {
    final batch = <T>[];
    for (final row in rows) {
      batch.add(decode(row));
      if (batch.length == 1024) {
        await collection.putAll(batch);
        batch.clear();
      }
    }
    if (batch.isNotEmpty) await collection.putAll(batch);
  }

  Future<RestoreBackupResponseModel> restore(
    RestoreBackupRequestModel request,
  ) async {
    final data = await compute(_decodeBackup, request.path);

    if (data['version'] != 1) {
      throw const FormatException('Unsupported file version');
    }
    final preferences = (data['preferences'] as Map<String, dynamic>? ?? {})
        .map(
          (key, value) =>
              MapEntry(key, value is List ? List<String>.from(value) : value),
        );

    await isar.writeTxn(() async {
      if (request.overwrite) {
        await isar.runIsars.clear();
        await isar.runPointIsars.clear();
        await isar.shoeIsars.clear();
        await isar.dailyStepsIsars.clear();
        await isar.personalRecordIsars.clear();
        await isar.weeklyReportIsars.clear();
        await isar.goalIsars.clear();
      }

      // Restore embedded local shoe images if present
      final shoeImages =
          data['shoeImages'] as Map<String, dynamic>? ?? const {};
      final restoredImagePaths = <String, String>{};
      if (shoeImages.isNotEmpty) {
        final docsDir = await getApplicationDocumentsDirectory();
        final photosDir = Directory(p.join(docsDir.path, 'shoe_photos'));
        if (!await photosDir.exists()) {
          await photosDir.create(recursive: true);
        }
        for (final entry in shoeImages.entries) {
          final payload = entry.value;
          if (payload is Map<String, dynamic>) {
            final encoded = payload['data'] as String?;
            final rawName = payload['fileName'] as String?;
            if (encoded != null && encoded.isNotEmpty) {
              try {
                final safeName = p.basename(
                  (rawName != null && rawName.isNotEmpty)
                      ? rawName
                      : '${entry.key}.jpg',
                );
                final outFile = File(p.join(photosDir.path, safeName));
                await outFile.writeAsBytes(base64Decode(encoded));
                restoredImagePaths[entry.key] = outFile.path;
              } catch (_) {}
            }
          }
        }
      }

      // Import shoes
      final shoesList = data['shoes'] as List<dynamic>? ?? [];
      for (final s in shoesList) {
        final clientShoeId = s['clientShoeId'] as String?;
        final existing = (!request.overwrite && clientShoeId != null)
            ? await isar.shoeIsars
                  .filter()
                  .clientShoeIdEqualTo(clientShoeId)
                  .findFirst()
            : null;
        final shoe = (existing ?? ShoeIsar())
          ..clientShoeId = clientShoeId
          ..name = s['name']
          ..brand = s['brand']
          ..imageUrl = restoredImagePaths[clientShoeId] ?? s['imageUrl']
          ..distanceM = (s['distanceM'] as num?)?.toDouble() ?? 0.0
          ..isActive = s['isActive'] ?? true
          ..createdAt = s['createdAt'] != null
              ? DateTime.parse(s['createdAt'])
              : null;
        await isar.shoeIsars.put(shoe);
      }

      // Restore the supplied rankings as-is. Never reuse scores from before
      // the restore when records are refreshed or the app next starts.
      await BestEffortCache.invalidate(isar, all: true);

      // Import runs
      final runsList = data['runs'] as List<dynamic>? ?? [];
      await _restoreRows(
        runsList,
        isar.runIsars,
        (r) => RunIsar()
          ..clientRunId = r['clientRunId']
          ..clientShoeId = r['clientShoeId']
          ..title = r['title']
          ..startTime = r['startTime'] != null
              ? DateTime.parse(r['startTime'])
              : null
          ..endTime = r['endTime'] != null ? DateTime.parse(r['endTime']) : null
          ..distanceM = (r['distanceM'] as num?)?.toDouble()
          ..durationS = r['durationS'] as int?
          ..avgPaceSPerKm = (r['avgPaceSPerKm'] as num?)?.toDouble()
          ..elevationGainM = (r['elevationGainM'] as num?)?.toDouble()
          ..activityType = r['activityType']
          ..stepCount = r['stepCount'] as int?
          ..avgStrideLengthM = (r['avgStrideLengthM'] as num?)?.toDouble()
          ..avgCadenceSpm = (r['avgCadenceSpm'] as num?)?.toDouble()
          ..avgGapSPerKm = (r['avgGapSPerKm'] as num?)?.toDouble()
          ..caloriesKcal = (r['caloriesKcal'] as num?)?.toDouble()
          ..status = r['status']
          ..aiSummary = r['aiSummary']
          ..aiAnalysis = r['aiAnalysis']
          ..subjectiveEffort = r['subjectiveEffort']
          ..conditions = r['conditions']
          ..weatherTemp = (r['weatherTemp'] as num?)?.toDouble()
          ..weatherCode = (r['weatherCode'] as num?)?.toDouble(),
      );

      // Import points
      final pointsList = data['points'] as List<dynamic>? ?? [];
      await _restoreRows(
        pointsList,
        isar.runPointIsars,
        (p) => RunPointIsar()
          ..clientRunId = p['clientRunId']
          ..lat = (p['lat'] as num).toDouble()
          ..lng = (p['lng'] as num).toDouble()
          ..elevation = (p['elevation'] as num?)?.toDouble()
          ..timestamp = p['timestamp'] != null
              ? DateTime.parse(p['timestamp'])
              : null
          ..accuracy = (p['accuracy'] as num?)?.toDouble()
          ..speed = (p['speed'] as num?)?.toDouble()
          ..cadence = p['cadence'] as int?
          ..isPaused = p['isPaused'] as bool? ?? false
          ..sequence = p['sequence'] as int,
      );

      // Import daily steps
      final stepsList = data['steps'] as List<dynamic>? ?? [];
      await _restoreRows(
        stepsList,
        isar.dailyStepsIsars,
        (st) => DailyStepsIsar()
          ..dateKey = st['dateKey']
          ..steps = st['steps'] ?? 0
          ..hourlySteps = List<int>.from(
            st['hourlySteps'] ?? List.filled(24, 0),
          )
          ..lastPedometerValue = st['lastPedometerValue'] ?? 0
          ..lastUpdated = st['lastUpdated'] != null
              ? DateTime.parse(st['lastUpdated'])
              : null,
      );

      // Import personal records
      final prList = data['personalRecords'] as List<dynamic>? ?? [];
      await _restoreRows(
        prList,
        isar.personalRecordIsars,
        (p) => PersonalRecordIsar()
          ..category = p['category']
          ..runId = p['runId']
          ..value = (p['value'] as num?)?.toDouble()
          ..achievedAt = p['achievedAt'] != null
              ? DateTime.parse(p['achievedAt'])
              : null
          ..rank = p['rank'] as int?
          ..source = p['source']
          ..proofUrl = p['proofUrl'],
      );

      // Import weekly reports
      final reportsList = data['weeklyReports'] as List<dynamic>? ?? [];
      await _restoreRows(
        reportsList,
        isar.weeklyReportIsars,
        (rep) => WeeklyReportIsar()
          ..year = rep['year']
          ..weekNumber = rep['weekNumber']
          ..startDate = rep['startDate'] != null
              ? DateTime.parse(rep['startDate'])
              : null
          ..endDate = rep['endDate'] != null
              ? DateTime.parse(rep['endDate'])
              : null
          ..totalDistanceM = (rep['totalDistanceM'] as num?)?.toDouble()
          ..totalDurationS = rep['totalDurationS'] as int?
          ..totalCalories = (rep['totalCalories'] as num?)?.toDouble()
          ..totalSteps = rep['totalSteps'] as int?
          ..runCount = rep['runCount'] as int?
          ..walkCount = rep['walkCount'] as int?
          ..avgPaceSPerKm = (rep['avgPaceSPerKm'] as num?)?.toDouble()
          ..avgCadenceSpm = (rep['avgCadenceSpm'] as num?)?.toDouble()
          ..avgStrideLengthM = (rep['avgStrideLengthM'] as num?)?.toDouble()
          ..dailyStatsJson = rep['dailyStatsJson'],
      );

      // Import goals
      final goalsList = data['goals'] as List<dynamic>? ?? [];
      for (final g in goalsList) {
        final key = (g['key'] as String?) ?? 'user_goals';
        final existing = !request.overwrite
            ? await isar.goalIsars.filter().keyEqualTo(key).findFirst()
            : null;
        final goal = (existing ?? GoalIsar())
          ..key = key
          ..dailyGoalMetric = (g['dailyGoalMetric'] as String?) ?? 'steps'
          ..dailyGoalTarget =
              (g['dailyGoalTarget'] as num?)?.toDouble() ?? 5000.0
          ..monthlyGoalMetric = (g['monthlyGoalMetric'] as String?) ?? 'steps'
          ..monthlyGoalTarget =
              (g['monthlyGoalTarget'] as num?)?.toDouble() ?? 150000.0;
        await isar.goalIsars.put(goal);
      }
    });

    // Restore preferences
    final prefs = _preferences;
    if (request.overwrite) {
      for(final key in prefs.getKeys()){
        if(!key.startsWith('ai_'))await prefs.remove(key);
      }
    }
    for (final entry in preferences.entries) {
      if(entry.key.startsWith('ai_'))continue;
      final val = entry.value;
      if (val is bool) {
        await prefs.setBool(entry.key, val);
      } else if (val is double) {
        await prefs.setDouble(entry.key, val);
      } else if (val is int) {
        await prefs.setInt(entry.key, val);
      } else if (val is String) {
        await prefs.setString(entry.key, val);
      } else if (val is List) {
        await prefs.setStringList(
          entry.key,
          val.map((e) => e.toString()).toList(),
        );
      }
    }

    // Restore embedded profile photo if present
    final profilePhoto = data['profilePhoto'];
    if (profilePhoto is Map<String, dynamic>) {
      final encoded = profilePhoto['data'] as String?;
      final rawName = profilePhoto['fileName'] as String?;
      if (encoded != null && encoded.isNotEmpty) {
        try {
          final docsDir = await getApplicationDocumentsDirectory();
          final photosDir = Directory(p.join(docsDir.path, 'profile_photos'));
          if (!await photosDir.exists()) {
            await photosDir.create(recursive: true);
          }
          final safeName = p.basename(
            (rawName != null && rawName.isNotEmpty) ? rawName : 'avatar.jpg',
          );
          final outFile = File(p.join(photosDir.path, safeName));
          await outFile.writeAsBytes(base64Decode(encoded));
          await prefs.setString('user_profile_photo_path', outFile.path);
        } catch (_) {}
      }
    }

    return RestoreBackupResponseModel(
      runs: (data['runs'] as List?)?.length ?? 0,
      shoes: (data['shoes'] as List?)?.length ?? 0,
    );
  }
}
