import 'package:isar/isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_point_isar.dart';
import '../../run_tracking/data/recorded_route_points.dart';
import 'package:trailhead_mobile/features/stats/data/models/personal_record_isar.dart';
import 'package:trailhead_mobile/features/stats/data/best_effort_cache.dart';
import '../domain/entities/manual_run.dart';
import '../domain/repositories/manual_run_repository.dart';

typedef DashboardHistory = ({
  List<({DateTime? startedAt, double distanceMeters})> activities,
  RunIsar? latest,
});

typedef ImportedRun = ({RunIsar run, List<RunPointIsar> points});

class RunHistoryRepository implements ManualRunRepository {
  final Isar _isar;

  RunHistoryRepository(this._isar);

  Future<List<RunIsar>> getCompletedRuns({
    int limit = 50,
    int offset = 0,
  }) async {
    return _isar.runIsars
        .filter()
        .statusEqualTo('completed')
        .sortByStartTimeDesc()
        .offset(offset)
        .limit(limit)
        .findAll();
  }

  Stream<List<RunIsar>> watchCompletedRuns({int limit = 50, int offset = 0}) {
    return _isar.runIsars
        .filter()
        .statusEqualTo('completed')
        .sortByStartTimeDesc()
        .offset(offset)
        .limit(limit)
        .watch(fireImmediately: true);
  }

  /// The streak needs timestamps, the chart needs distances, and only the
  /// most recent activity needs a full record. Read one consistent snapshot.
  Stream<DashboardHistory> watchDashboardRuns() {
    final completed = _isar.runIsars
        .where(sort: Sort.desc)
        .anyStartTime()
        .filter()
        .statusEqualTo('completed');
    return completed
        .limit(500)
        .watchLazy(fireImmediately: true)
        .asyncMap(
          (_) => _isar.txn<DashboardHistory>(() async {
            final starts = await completed
                .limit(501)
                .startTimeProperty()
                .findAll();
            // An index can order ties differently from the original sort,
            // including a tie across the 500-activity boundary.
            for (var i = 1; i < starts.length; i++) {
              if (starts[i] == starts[i - 1]) {
                final rows = await getCompletedRuns(limit: 500);
                return (
                  activities: [
                    for (final row in rows)
                      (
                        startedAt: row.startTime,
                        distanceMeters: row.distanceM ?? 0.0,
                      ),
                  ],
                  latest: rows.firstOrNull,
                );
              }
            }
            final distances = await completed
                .limit(500)
                .distanceMProperty()
                .findAll();
            return (
              activities: [
                for (var i = 0; i < distances.length; i++)
                  (startedAt: starts[i], distanceMeters: distances[i] ?? 0.0),
              ],
              latest: await completed.findFirst(),
            );
          }),
        );
  }

  Stream<List<RunIsar>> watchPeriod(DateTime start, DateTime end) => _isar
      .runIsars
      .filter()
      .statusEqualTo('completed')
      .startTimeGreaterThan(start, include: true)
      .startTimeLessThan(end)
      .sortByStartTimeDesc()
      .watch(fireImmediately: true);

  Future<RunIsar?> getRunById(int id) async {
    return _isar.runIsars.get(id);
  }

  Future<RunIsar?> getRunByClientRunId(String clientRunId) async {
    return _isar.runIsars.where().clientRunIdEqualTo(clientRunId).findFirst();
  }

  Future<List<RunPointIsar>> getRunPoints(String clientRunId) =>
      readRecordedRoute(_isar, clientRunId);

  Future<void> deleteRun(int id, {String? clientRunId}) async {
    await _isar.writeTxn(() => _deleteRun(id, clientRunId));
    await BestEffortCache.refresh(_isar);
  }

  Future<void> deleteRuns(Set<int> ids) async {
    await _isar.writeTxn(() async {
      for (final id in ids) {
        await _deleteRun(id, null);
      }
    });
    await BestEffortCache.refresh(_isar);
  }

  Future<void> _deleteRun(int id, String? clientRunId) async {
    var run = await _isar.runIsars.get(id);
    if (run == null && clientRunId != null && clientRunId.isNotEmpty) {
      run = await _isar.runIsars
          .where()
          .clientRunIdEqualTo(clientRunId)
          .findFirst();
    }
    final trackingId = run?.clientRunId ?? clientRunId;
    if (run != null) await _isar.runIsars.delete(run.id);
    await BestEffortCache.invalidate(_isar, runId: run?.id);
    if (trackingId == null || trackingId.isEmpty) return;
    await _isar.runPointIsars
        .where()
        .clientRunIdEqualTo(trackingId)
        .deleteAll();
    await _isar.personalRecordIsars
        .filter()
        .runIdEqualTo(trackingId)
        .deleteAll();
  }

  /// GPX IDs are new. Invalidate once per transaction, then rerank once
  /// after the importer has committed all successful batches.
  Future<void> insertImportedRuns(List<ImportedRun> batch) =>
      _isar.writeTxn(() async {
        await _isar.runIsars.putAll([for (final item in batch) item.run]);
        await _isar.runPointIsars.putAll([
          for (final item in batch) ...item.points,
        ]);
        await BestEffortCache.invalidate(_isar);
      });

  Future<void> finishImport() => BestEffortCache.refresh(_isar);

  Future<void> saveRun(
    RunIsar run, [
    List<RunPointIsar> points = const [],
  ]) async {
    await _isar.writeTxn(() async {
      final id = await _isar.runIsars.put(run);
      await BestEffortCache.invalidate(_isar, runId: id);
      if (points.isNotEmpty) {
        await _isar.runPointIsars.putAll(points);
      }
    });
    if (run.status == 'completed') {
      await BestEffortCache.refresh(_isar);
    }
  }

  @override
  Future<void> saveManualRun(ManualRun manualRun) {
    final now = manualRun.endTime;
    final distanceMeters = manualRun.distanceKm * 1000;
    final run = RunIsar()
      ..clientRunId = manualRun.clientRunId
      ..startTime = manualRun.startTime
      ..endTime = manualRun.endTime
      ..distanceM = distanceMeters
      ..durationS = 3600
      ..avgPaceSPerKm = 3600 / manualRun.distanceKm
      ..title = 'Manual Run'
      ..synced = false
      ..status = 'completed'
      ..subjectiveEffort = manualRun.subjectiveEffort
      ..conditions = manualRun.conditions
      ..lastModifiedAt = now;
    return saveRun(run);
  }
}
