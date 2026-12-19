import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trailhead_mobile/features/data_management/data/data_management_request_model_restore.dart';
import 'package:trailhead_mobile/features/data_management/data/data_management_service_export.dart';
import 'package:trailhead_mobile/features/data_management/data/data_management_service_restore.dart';
import 'package:trailhead_mobile/features/goals/data/models/goal_isar.dart';
import 'package:trailhead_mobile/features/history/data/run_history_repository.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/daily_steps_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_point_isar.dart';
import 'package:trailhead_mobile/features/shoes/data/models/shoe_isar.dart';
import 'package:trailhead_mobile/features/stats/data/models/best_effort_cache_isar.dart';
import 'package:trailhead_mobile/features/stats/data/models/personal_record_isar.dart';
import 'package:trailhead_mobile/features/stats/data/models/weekly_report_isar.dart';
import 'package:trailhead_mobile/features/stats/data/weekly_report_service.dart';
import 'package:trailhead_mobile/features/you/data/you_request_model_gpx_import.dart';
import 'package:trailhead_mobile/features/you/data/you_service_gpx_import.dart';

class _CountingHistory extends RunHistoryRepository {
  _CountingHistory(super.isar);
  int refreshes = 0;
  final batches = <int>[];

  @override
  Future<void> insertImportedRuns(List<ImportedRun> batch) {
    batches.add(batch.length);
    return super.insertImportedRuns(batch);
  }

  @override
  Future<void> finishImport() {
    refreshes++;
    return super.finishImport();
  }
}

RunIsar activity(int i, DateTime date) => RunIsar()
  ..clientRunId = 'r$i'
  ..status = 'completed'
  ..startTime = date
  ..distanceM = 1000.0 * i
  ..durationS = 400 * i;

void main() {
  group('Large histories', () {
    late Directory dir;
    late Isar db;
    setUpAll(() async {
      await Isar.initializeIsarCore(
        libraries: {Abi.current(): File('libisar.dylib').absolute.path},
      );
    });
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('trailhead_bulk');
      db = await Isar.open(
        [
          RunIsarSchema,
          RunPointIsarSchema,
          ShoeIsarSchema,
          DailyStepsIsarSchema,
          PersonalRecordIsarSchema,
          WeeklyReportIsarSchema,
          GoalIsarSchema,
          BestEffortCacheIsarSchema,
        ],
        directory: dir.path,
        inspector: false,
      );
    });
    tearDown(() async {
      await db.close(deleteFromDisk: true);
      await dir.delete(recursive: true);
    });

    test(
      'dashboard maintains completed order, ties and the 500 activity boundary',
      () async {
        final history = RunHistoryRepository(db);
        final empty = await history.watchDashboardRuns().first;
        expect(empty.activities, isEmpty);
        expect(empty.latest, isNull);
        final start = DateTime(2025);
        final runs = [
          for (var i = 0; i < 510; i++)
            activity(i, start.add(Duration(hours: i))),
        ];
        runs.last.status = 'running';
        await db.writeTxn(() => db.runIsars.putAll(runs));
        Future<void> check() async {
          final expected = await history.getCompletedRuns(limit: 500);
          final actual = await history.watchDashboardRuns().first;
          expect(actual.latest?.id, expected.first.id);
          expect(actual.activities, [
            for (final run in expected)
              (startedAt: run.startTime, distanceMeters: run.distanceM),
          ]);
        }

        await check();
        await db.writeTxn(
          () => db.runIsars.put(activity(600, runs[508].startTime!)),
        );
        await check();
      },
    );

    test(
      'weekly refresh preserves split months and reuses only unchanged weeks',
      () async {
        final service = WeeklyReportService(db);
        final runs = [
          activity(1, DateTime(2026, 11, 30)),
          activity(2, DateTime(2026, 12, 1))..activityType = 'walk',
          activity(3, DateTime(2026, 12, 8)),
        ];
        await db.writeTxn(() => db.runIsars.putAll(runs));
        final before = await service.loadReports();
        expect(before.map((r) => r.totalDistanceM), [3000, 2000, 1000]);
        expect(before[1].walkCount, 1);
        expect(
          (await service.getWeeklyReportsHistory()).last.totalDistanceM,
          3000,
        );
        await db.writeTxn(() => db.runIsars.put(runs.first..distanceM = 4000));
        final after = await service.loadReports();
        expect(identical(before.first, after.first), isTrue);
        expect(after.last.totalDistanceM, 4000);
        expect(
          (await service.getWeeklyReportsHistory()).last.totalDistanceM,
          6000,
        );
        await db.writeTxn(() => db.runIsars.delete(runs.last.id));
        expect(await service.loadReports(), hasLength(2));
        expect(await db.weeklyReportIsars.count(), 1);
      },
    );

    test('GPX batches keep file errors in order and rerank once', () async {
      final history = _CountingHistory(db);
      final file = await File('${dir.path}/sample.gpx').writeAsString(
        '<gpx><trk><trkseg><trkpt lat="1" lon="2"><time>2026-01-01T00:00:00Z</time></trkpt>'
        '<trkpt lat="1.001" lon="2"><time>2026-01-01T00:01:00Z</time></trkpt></trkseg></trk></gpx>',
      );
      final invalid = await File(
        '${dir.path}/invalid.gpx',
      ).writeAsString('invalid');
      final result = await YouGpxImportService(history).importFiles(
        YouGpxImportRequestModel(
          filePaths: [
            invalid.path,
            ...List.filled(13, file.path),
            '${dir.path}/missing.gpx',
          ],
        ),
      );
      expect(result.failedFiles, ['invalid.gpx', 'missing.gpx']);
      expect(result.importedCount, 13);
      expect(history.batches, [12, 1]);
      expect(history.refreshes, 1);
      expect(await db.runPointIsars.count(), 26);
      expect(await db.personalRecordIsars.count(), greaterThan(0));
    });

    test('failed export leaves an existing backup untouched', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final target = await File(
        '${dir.path}/previous.json',
      ).writeAsString('previous');
      await db.writeTxn(
        () => db.runIsars.put(
          activity(1, DateTime(2026))..distanceM = double.infinity,
        ),
      );
      await expectLater(
        DataExportService(db, prefs).writeBackup(target),
        throwsA(isA<JsonUnsupportedObjectError>()),
      );
      expect(await target.readAsString(), 'previous');
    });

    test(
      'v1 backup round trip, sparse IDs, multi-page rollback and preferences',
      () async {
        SharedPreferences.setMockInitialValues({
          'key': 'value',
          'strings': <String>['one', 'two'],
        });
        final prefs = await SharedPreferences.getInstance();
        final target = File('${dir.path}/backup.json');
        final exporter = DataExportService(db, prefs);
        await exporter.writeBackup(target);
        expect(jsonDecode(await target.readAsString())['points'], isEmpty);
        await db.writeTxn(() async {
          await db.runIsars.put(activity(1, DateTime(2026))..title = 'run "A"');
          await db.runPointIsars.putAll([
            for (var i = 0; i < 2050; i++)
              RunPointIsar()
                ..id = 2 * i + 1
                ..sequence = i
                ..clientRunId = 'r1'
                ..lat = 10
                ..lng = 20
                ..isPaused = i.isOdd,
          ]);
          await db.personalRecordIsars.put(
            PersonalRecordIsar()
              ..source = 'manual'
              ..value = 3.5,
          );
          await db.shoeIsars.put(
            ShoeIsar()
              ..clientShoeId = 's'
              ..name = 'shoe',
          );
          await db.dailyStepsIsars.put(
            DailyStepsIsar()
              ..dateKey = '2026-01-01'
              ..steps = 42,
          );
          await db.goalIsars.put(
            GoalIsar()
              ..key = 'user_goals'
              ..dailyGoalTarget = 1000,
          );
        });
        await WeeklyReportService(db).loadReports();
        await exporter.writeBackup(target);
        final json = jsonDecode(await target.readAsString());
        expect(json['version'], 1);
        expect(json['points'].length, 2050);
        expect(json['points'][1024]['sequence'], 1024);
        expect(json['runs'].first['title'], 'run "A"');
        final importer = DataImportService(db, prefs);
        final request = RestoreBackupRequestModel(
          path: target.path,
          overwrite: true,
        );
        await prefs.clear();
        await importer.restore(request);
        expect(prefs.getStringList('strings'), ['one', 'two']);
        expect(await db.runPointIsars.count(), 2050);
        expect(
          (await db.runPointIsars.where().findAll()).last.isPaused,
          isTrue,
        );
        expect((await db.dailyStepsIsars.where().findFirst())!.steps, 42);
        expect(await db.shoeIsars.count(), 1);
        expect(await db.goalIsars.count(), 1);
        expect(await db.personalRecordIsars.count(), 1);
        expect(await db.weeklyReportIsars.count(), 1);
        json['points'].last['lat'] = 'bad';
        json['runs'].first['title'] = 'bad';
        await target.writeAsString(jsonEncode(json));
        await expectLater(importer.restore(request), throwsA(isA<TypeError>()));
        expect(await db.runPointIsars.count(), 2050);
        expect((await db.runIsars.where().findFirst())!.title, 'run "A"');
      },
    );
  }, skip: !Platform.isMacOS);
}
