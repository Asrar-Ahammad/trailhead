import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_use_case_session_metrics.dart';
import 'package:trailhead_mobile/features/stats/data/stats_repository_implementation_personal_records.dart';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:trailhead_mobile/features/history/data/run_history_repository.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_point_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/run_tracking_repository_live_session.dart';
import 'package:trailhead_mobile/features/stats/data/best_effort_cache.dart';
import 'package:trailhead_mobile/features/stats/data/models/best_effort_cache_isar.dart';
import 'package:trailhead_mobile/features/stats/data/models/personal_record_isar.dart';

void main() {
  test(
    'upgrades existing history, reuses scores, promotes fourth and preserves manual records',
    () async {
      await Isar.initializeIsarCore(
        libraries: {Abi.current(): File('libisar.dylib').absolute.path},
      );
      final dir = await Directory.systemTemp.createTemp('trailhead_cache');
      const schemas = [
        RunIsarSchema,
        RunPointIsarSchema,
        PersonalRecordIsarSchema,
      ];
      final old = await Isar.open(
        schemas,
        directory: dir.path,
        inspector: false,
      );
      final runs = [
        for (var i = 1; i <= 4; i++)
          RunIsar()
            ..clientRunId = 'run$i'
            ..status = 'completed'
            ..distanceM = i * 1000.0
            ..durationS = 1800
            ..startTime = DateTime(2026, 1, i),
      ];
      await old.writeTxn(() async {
        await old.runIsars.putAll(runs);
        await old.personalRecordIsars.put(
          PersonalRecordIsar()..source = 'manual',
        );
        await old.runPointIsars.putAll([
          for (var i = 1; i <= 2; i++)
            RunPointIsar()
              ..clientRunId = 'run$i'
              ..lat = 10
              ..lng = 20
              ..sequence = i
              ..elevation = i * 50.0,
        ]);
      });
      await old.close();
      final db = await Isar.open(
        [...schemas, BestEffortCacheIsarSchema],
        directory: dir.path,
        inspector: false,
      );
      addTearDown(() async {
        await db.close(deleteFromDisk: true);
        await dir.delete(recursive: true);
      });
      final live = LiveSessionRepository(db);
      expect((await live.readRouteSeed('run1')).sequence, 1);
      expect(await live.lastSequence('run2'), 2);
      await BestEffortCache.refresh(db);
      Future<List<PersonalRecordIsar>> longest() => db.personalRecordIsars
          .filter()
          .categoryEqualTo('longest_run')
          .sortByRank()
          .findAll();
      final original = await longest();
      expect(original.map((r) => r.runId), ['run4', 'run3', 'run2']);
      await BestEffortCache.refresh(db);
      expect((await longest()).map((r) => r.id), original.map((r) => r.id));
      final history = RunHistoryRepository(db);
      await history.deleteRun(runs.last.id);
      expect((await longest()).map((r) => r.runId), ['run3', 'run2', 'run1']);
      await history.saveRun(runs.first..distanceM = 9000);
      expect((await longest()).first.value, 9000);
      expect(
        await db.personalRecordIsars.filter().sourceEqualTo('manual').count(),
        1,
      );
      expect(await db.bestEffortCacheIsars.count(), 4);
      await live.save(
        RunIsar()
          ..clientRunId = 'live'
          ..status = 'running'
          ..startTime = DateTime(2026, 2),
      );
      await live.complete(
        'live',
        const SessionMetrics(
          distance: 12000,
          duration: 3600,
          steps: 10000,
          elevation: 100,
          weight: null,
        ),
        DateTime(2026, 2, 1, 1),
        null,
      );
      final records = PersonalRecordsIsar(db);
      expect(await records.hasBestEffortForRun('live'), isTrue);
      expect((await longest()).first.runId, 'live');
      await records.recomputeBestEfforts(force: true);
      expect((await longest()).map((r) => r.runId), ['live', 'run1', 'run3']);
    },
    skip: !Platform.isMacOS,
  );
}
