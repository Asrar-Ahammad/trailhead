import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../domain/data_management_use_case_name_exports.dart';
import '../../../shared/files/downloads_directory.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../../run_tracking/data/models/run_point_isar.dart';
import '../../shoes/data/models/shoe_isar.dart';
import '../../run_tracking/data/models/daily_steps_isar.dart';
import '../../stats/data/models/personal_record_isar.dart';
import '../../stats/data/models/weekly_report_isar.dart';
import '../../goals/data/models/goal_isar.dart';
import '../../history/application/gpx_export_util.dart';

class DataExportService {
  final Isar isar;
  final SharedPreferences _preferences;

  DataExportService(this.isar, this._preferences);

  /// Publish only after all pages have been flushed. Keep the previous
  /// backup intact if encoding or the filesystem fails midway.
  Future<File> writeBackup(File destination) async {
    final staging = await destination.parent.createTemp('.trailhead-');
    final partial = File(p.join(staging.path, 'backup.json'));
    try {
      final sink = partial.openWrite();
      try {
        await _writeJson(sink);
        await sink.flush();
      } finally {
        await sink.close();
      }
      return await partial.rename(destination.path);
    } finally {
      await staging.delete(recursive: true);
    }
  }

  static const _pageSize = 1024;

  Future<void> _writeRows<T>(
    IOSink sink,
    String key,
    Future<List<T>> Function(int? cursor) read,
    int Function(T row) id,
    Map<String, dynamic> Function(T row) toMap,
  ) async {
    sink.write(',"$key":[');
    int? cursor;
    while (true) {
      final rows = await read(cursor);
      if (rows.isEmpty) break;
      final page = await compute(
        jsonEncode,
        rows.map(toMap).toList(growable: false),
      );
      if (cursor != null) sink.write(',');
      sink.write(page.substring(1, page.length - 1));
      await sink.flush();
      if (rows.length < _pageSize) break;
      cursor = id(rows.last);
    }
    sink.write(']');
  }

  Future<Map<String, String>?> _photo(String? path) async {
    if (path == null ||
        path.isEmpty ||
        path.startsWith('http://') ||
        path.startsWith('https://')) {
      return null;
    }
    try {
      final bytes = await File(path).readAsBytes();
      return {'fileName': p.basename(path), 'data': base64Encode(bytes)};
    } on FileSystemException {
      return null;
    }
  }

  Future<void> _writeJson(IOSink sink) async {
    final photos = <String, String?>{};
    final preferences = {
      for (final key in _preferences.getKeys()) if(!key.startsWith('ai_')) key: _preferences.get(key),
    };
    sink.write(
      '{"version":1,"exportedAt":${jsonEncode(DateTime.now().toIso8601String())}',
    );
    // All pages share a read snapshot, including runs and their GPS points.
    await isar.txn(() async {
      await _writeRows<RunIsar>(
        sink,
        'runs',
        (cursor) => isar.runIsars
            .where()
            .idGreaterThan(cursor ?? Isar.minId, include: cursor == null)
            .limit(_pageSize)
            .findAll(),
        (row) => row.id,
        (r) => {
          'clientRunId': r.clientRunId,
          'clientShoeId': r.clientShoeId,
          'title': r.title,
          'startTime': r.startTime?.toIso8601String(),
          'endTime': r.endTime?.toIso8601String(),
          'distanceM': r.distanceM,
          'durationS': r.durationS,
          'avgPaceSPerKm': r.avgPaceSPerKm,
          'elevationGainM': r.elevationGainM,
          'activityType': r.activityType,
          'stepCount': r.stepCount,
          'avgStrideLengthM': r.avgStrideLengthM,
          'avgCadenceSpm': r.avgCadenceSpm,
          'avgGapSPerKm': r.avgGapSPerKm,
          'caloriesKcal': r.caloriesKcal,
          'status': r.status,
          'aiSummary': r.aiSummary,
          'aiAnalysis': r.aiAnalysis,
          'subjectiveEffort': r.subjectiveEffort,
          'conditions': r.conditions,
          'weatherTemp': r.weatherTemp,
          'weatherCode': r.weatherCode,
        },
      );
      await _writeRows<RunPointIsar>(
        sink,
        'points',
        (cursor) => isar.runPointIsars
            .where()
            .idGreaterThan(cursor ?? Isar.minId, include: cursor == null)
            .limit(_pageSize)
            .findAll(),
        (row) => row.id,
        (p) => {
          'clientRunId': p.clientRunId,
          'lat': p.lat,
          'lng': p.lng,
          'elevation': p.elevation,
          'timestamp': p.timestamp?.toIso8601String(),
          'accuracy': p.accuracy,
          'speed': p.speed,
          'cadence': p.cadence,
          'isPaused': p.isPaused,
          'sequence': p.sequence,
        },
      );
      await _writeRows<ShoeIsar>(
        sink,
        'shoes',
        (cursor) => isar.shoeIsars
            .where()
            .idGreaterThan(cursor ?? Isar.minId, include: cursor == null)
            .limit(_pageSize)
            .findAll(),
        (row) => row.id,
        (s) {
          if (s.clientShoeId != null) photos[s.clientShoeId!] = s.imageUrl;
          return {
            'clientShoeId': s.clientShoeId,
            'name': s.name,
            'brand': s.brand,
            'imageUrl': s.imageUrl,
            'distanceM': s.distanceM,
            'isActive': s.isActive,
            'createdAt': s.createdAt?.toIso8601String(),
          };
        },
      );
      await _writeRows<DailyStepsIsar>(
        sink,
        'steps',
        (cursor) => isar.dailyStepsIsars
            .where()
            .idGreaterThan(cursor ?? Isar.minId, include: cursor == null)
            .limit(_pageSize)
            .findAll(),
        (row) => row.id,
        (st) => {
          'dateKey': st.dateKey,
          'steps': st.steps,
          'hourlySteps': st.hourlySteps,
          'lastPedometerValue': st.lastPedometerValue,
          'lastUpdated': st.lastUpdated?.toIso8601String(),
        },
      );
      await _writeRows<PersonalRecordIsar>(
        sink,
        'personalRecords',
        (cursor) => isar.personalRecordIsars
            .where()
            .idGreaterThan(cursor ?? Isar.minId, include: cursor == null)
            .limit(_pageSize)
            .findAll(),
        (row) => row.id,
        (p) => {
          'category': p.category,
          'runId': p.runId,
          'value': p.value,
          'achievedAt': p.achievedAt?.toIso8601String(),
          'rank': p.rank,
          'source': p.source,
          'proofUrl': p.proofUrl,
        },
      );
      await _writeRows<WeeklyReportIsar>(
        sink,
        'weeklyReports',
        (cursor) => isar.weeklyReportIsars
            .where()
            .idGreaterThan(cursor ?? Isar.minId, include: cursor == null)
            .limit(_pageSize)
            .findAll(),
        (row) => row.id,
        (rep) => {
          'year': rep.year,
          'weekNumber': rep.weekNumber,
          'startDate': rep.startDate?.toIso8601String(),
          'endDate': rep.endDate?.toIso8601String(),
          'totalDistanceM': rep.totalDistanceM,
          'totalDurationS': rep.totalDurationS,
          'totalCalories': rep.totalCalories,
          'totalSteps': rep.totalSteps,
          'runCount': rep.runCount,
          'walkCount': rep.walkCount,
          'avgPaceSPerKm': rep.avgPaceSPerKm,
          'avgCadenceSpm': rep.avgCadenceSpm,
          'avgStrideLengthM': rep.avgStrideLengthM,
          'dailyStatsJson': rep.dailyStatsJson,
        },
      );
      await _writeRows<GoalIsar>(
        sink,
        'goals',
        (cursor) => isar.goalIsars
            .where()
            .idGreaterThan(cursor ?? Isar.minId, include: cursor == null)
            .limit(_pageSize)
            .findAll(),
        (row) => row.id,
        (g) => {
          'key': g.key,
          'dailyGoalMetric': g.dailyGoalMetric,
          'dailyGoalTarget': g.dailyGoalTarget,
          'monthlyGoalMetric': g.monthlyGoalMetric,
          'monthlyGoalTarget': g.monthlyGoalTarget,
        },
      );
    });
    sink.write(',"shoeImages":{');
    var first = true;
    for (final entry in photos.entries) {
      final image = await _photo(entry.value);
      if (image == null) continue;
      if (!first) sink.write(',');
      first = false;
      sink.write('${jsonEncode(entry.key)}:${jsonEncode(image)}');
      await sink.flush();
    }
    final profile = await _photo(
      preferences['user_profile_photo_path'] as String?,
    );
    sink.write(
      '},"profilePhoto":${jsonEncode(profile)},"preferences":${jsonEncode(preferences)}}',
    );
  }

  /// Writes data to a temporary file (ideal for sharing via system share sheet)
  Future<File> exportData() async {
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/trailhead_export.json');
    return writeBackup(file);
  }

  Future<void> _requestDownloadsAccess() async {
    if (!Platform.isAndroid) return;
    final status = await Permission.storage.status;
    if (!status.isGranted && !status.isPermanentlyDenied) {
      await Permission.storage.request();
    }
  }

  /// Exports full JSON backup directly into the user-accessible Downloads folder
  Future<File> saveBackupToDownloads() async {
    await _requestDownloadsAccess();
    final fileName = backupFileName(DateTime.now());

    final downloadDir = await resolveDownloadsDirectory();
    final file = File('${downloadDir.path}/$fileName');
    return writeBackup(file);
  }

  /// Exports all completed GPS runs as individual .gpx files into Downloads/Trailhead_GPX/
  Future<int> exportAllRunsGpxToDownloads() async {
    await _requestDownloadsAccess();
    final runs = await isar.runIsars
        .where()
        .filter()
        .statusEqualTo('completed')
        .findAll();
    final downloadDir = await resolveDownloadsDirectory();
    final gpxDir = Directory('${downloadDir.path}/Trailhead_GPX');
    if (!await gpxDir.exists()) {
      await gpxDir.create(recursive: true);
    }

    int exportedCount = 0;
    for (final run in runs) {
      if (run.clientRunId == null) continue;
      final points = await isar.runPointIsars
          .where()
          .clientRunIdEqualTo(run.clientRunId!)
          .findAll();
      if (points.length < 2) continue;

      final gpxXml = GpxExportUtil.generateGpxXml(run, points);
      final fileName = routeExportFileName(
        startTime: run.startTime,
        distanceMeters: run.distanceM,
        title: run.title,
      );

      final file = File('${gpxDir.path}/$fileName');
      await file.writeAsString(gpxXml);
      exportedCount++;
    }
    return exportedCount;
  }
}
