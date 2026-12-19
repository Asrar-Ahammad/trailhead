import 'package:flutter/foundation.dart';
import 'package:isar/isar.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../../run_tracking/data/models/run_point_isar.dart';
import '../domain/stats_use_case_best_efforts.dart';
import 'models/best_effort_cache_isar.dart';
import 'models/personal_record_isar.dart';

/// Derived data only. Bump the version when the scoring rules change.
class BestEffortCache {
  static const _version = 1;

  /// Called inside the same transaction as the activity mutation. A crash
  /// before reranking leaves the marker dirty for the next launch.
  static Future<void> invalidate(
    Isar db, {
    int? runId,
    bool all = false,
  }) async {
    final cache = db.bestEffortCacheIsars;
    final revision = (await cache.get(0))?.revision ?? 0;
    if (all) await cache.clear();
    if (runId != null) await cache.delete(runId);
    await cache.put(
      BestEffortCacheIsar()
        ..id = 0
        ..revision = revision + 1,
    );
  }

  static Future<void> refresh(Isar db) async {
    final cache = db.bestEffortCacheIsars;
    while (true) {
      final marker = await cache.get(0);
      if (marker?.version == _version) return;
      final revision = marker?.revision ?? 0;
      final runs = await db.runIsars
          .filter()
          .statusEqualTo('completed')
          .findAll();
      final cached = {
        for (final row in await cache.where().findAll())
          if (row.version == _version) row.id: row,
      };
      final updates = <BestEffortCacheIsar>[];
      final candidates = <ComputedBestEffort>[];
      for (final run in runs) {
        final id = run.clientRunId;
        if (id == null || id.isEmpty) continue;
        final existing = cached[run.id];
        final BestEffortCacheIsar row;
        if (existing == null || existing.runId != id) {
          final points = await db.runPointIsars
              .where()
              .clientRunIdEqualTo(id)
              .findAll();
          final input = (run: run, points: points);
          row = points.isEmpty ? _score(input) : await compute(_score, input);
          updates.add(row);
        } else {
          row = existing;
        }
        for (var i = 0; i < row.categories.length; i++) {
          candidates.add(
            ComputedBestEffort(
              category: row.categories[i],
              value: row.values[i],
              achievedAt: row.achievedAt!,
              rank: 1,
              runId: id,
            ),
          );
        }
      }
      final records = rankBestEfforts(candidates)
          .map(
            (item) => PersonalRecordIsar()
              ..category = item.category
              ..value = item.value
              ..achievedAt = item.achievedAt
              ..rank = item.rank
              ..source = 'best_effort'
              ..runId = item.runId,
          )
          .toList();
      final done = await db.writeTxn(() async {
        // A concurrent import, deletion or restore supersedes this snapshot.
        final current = await cache.get(0);
        if (current?.version == _version) return true;
        if ((current?.revision ?? 0) != revision) return false;
        await cache.putAll([
          ...updates,
          BestEffortCacheIsar()
            ..id = 0
            ..revision = revision
            ..version = _version,
        ]);
        await db.personalRecordIsars
            .filter()
            .sourceEqualTo('best_effort')
            .deleteAll();
        if (records.isNotEmpty) await db.personalRecordIsars.putAll(records);
        return true;
      });
      if (done) return;
    }
  }

  static BestEffortCacheIsar _score(
    ({RunIsar run, List<RunPointIsar> points}) input,
  ) {
    final run = input.run;
    final scores = computeAllBestEfforts(
      runs: [run],
      pointsByRunId: {run.clientRunId!: input.points},
    );
    return BestEffortCacheIsar()
      ..id = run.id
      ..version = _version
      ..runId = run.clientRunId
      ..achievedAt = run.startTime ?? run.endTime
      ..categories = [for (final score in scores) score.category]
      ..values = [for (final score in scores) score.value];
  }
}
