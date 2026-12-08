import 'package:isar/isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_point_isar.dart';
import '../domain/stats_repository_personal_records.dart';
import '../domain/stats_use_case_best_efforts.dart';
import 'models/personal_record_isar.dart';

class PersonalRecordsIsar implements PersonalRecordsRepository {
  final Isar _isar;

  PersonalRecordsIsar(this._isar);

  PersonalRecord _toDomain(PersonalRecordIsar isar) {
    return PersonalRecord(
      id: isar.id.toString(),
      category: isar.category ?? '',
      value: isar.value ?? 0.0,
      achievedAt: isar.achievedAt ?? DateTime.now(),
      rank: isar.rank ?? 1,
      source: isar.source ?? 'manual',
      runId: isar.runId,
      proofUrl: isar.proofUrl,
    );
  }

  @override
  Future<bool> hasBestEffortForRun(String id) => _isar.personalRecordIsars
      .filter()
      .runIdEqualTo(id)
      .sourceEqualTo('best_effort')
      .isNotEmpty();

  @override
  Stream<RecordGroup> watchRecords() => _isar.personalRecordIsars
      .where()
      .watch(fireImmediately: true)
      .map(_group);

  RecordGroup _group(List<PersonalRecordIsar> allRecords) {
    final bestEffort = allRecords
        .where((r) => r.source == 'best_effort')
        .map(_toDomain)
        .toList()
      ..sort((a, b) => a.rank.compareTo(b.rank));

    final manual = allRecords
        .where((r) => r.source == 'manual')
        .map(_toDomain)
        .toList()
      ..sort((a, b) => a.rank.compareTo(b.rank));

    return RecordGroup(bestEffort: bestEffort, manual: manual);
  }

  @override
  Future<void> recomputeBestEfforts() => recomputeBestEffortsInIsar(_isar);

  /// Recomputes all `best_effort` records from completed runs and GPS points.
  static Future<void> recomputeBestEffortsInIsar(Isar isar) async {
    final runs = await isar.runIsars
        .filter()
        .statusEqualTo('completed')
        .findAll();

    final pointsByRunId = <String, List<RunPointIsar>>{};
    for (final run in runs) {
      final runId = run.clientRunId;
      if (runId == null || runId.isEmpty) continue;
      final points = await isar.runPointIsars
          .filter()
          .clientRunIdEqualTo(runId)
          .findAll();
      if (points.isNotEmpty) {
        pointsByRunId[runId] = points;
      }
    }

    final computed = computeAllBestEfforts(
      runs: runs,
      pointsByRunId: pointsByRunId,
    );

    final nextRows = computed
        .map(
          (item) => PersonalRecordIsar()
            ..category = item.category
            ..value = item.value
            ..achievedAt = item.achievedAt
            ..rank = item.rank
            ..source = 'best_effort'
            ..runId = item.runId,
        )
        .toList(growable: false);

    await isar.writeTxn(() async {
      await isar.personalRecordIsars
          .filter()
          .sourceEqualTo('best_effort')
          .deleteAll();
      if (nextRows.isNotEmpty) {
        await isar.personalRecordIsars.putAll(nextRows);
      }
    });
  }

  @override
  Future<PersonalRecord> addManualRecord(
    String category,
    double value,
    DateTime date,
    String? proofUrl,
  ) async {
    final normalizedCategory = category.trim().toLowerCase();
    final pr = PersonalRecordIsar()
      ..category = normalizedCategory
      ..value = value
      ..achievedAt = date
      ..source = 'manual'
      ..rank = 1
      ..proofUrl = proofUrl;

    await _isar.writeTxn(() async {
      await _isar.personalRecordIsars.put(pr);
      await _rerankManualCategory(_isar, normalizedCategory);
    });

    final updated = await _isar.personalRecordIsars.get(pr.id);
    return _toDomain(updated ?? pr);
  }

  @override
  Future<void> deleteManualRecord(String id) async {
    final idInt = int.tryParse(id);
    if (idInt == null) return;

    await _isar.writeTxn(() async {
      final record = await _isar.personalRecordIsars.get(idInt);
      if (record?.source == 'manual') {
        final category = record!.category ?? '';
        await _isar.personalRecordIsars.delete(idInt);
        if (category.isNotEmpty) {
          await _rerankManualCategory(_isar, category);
        }
      }
    });
  }

  static Future<void> _rerankManualCategory(Isar isar, String category) async {
    final rows = await isar.personalRecordIsars
        .filter()
        .sourceEqualTo('manual')
        .categoryEqualTo(category, caseSensitive: false)
        .findAll();
    if (rows.isEmpty) return;

    final higherIsBetter = isHigherBetterCategory(category);
    rows.sort((a, b) {
      final av = a.value ?? 0.0;
      final bv = b.value ?? 0.0;
      return higherIsBetter ? bv.compareTo(av) : av.compareTo(bv);
    });

    for (var i = 0; i < rows.length; i++) {
      rows[i].rank = i + 1;
    }
    await isar.personalRecordIsars.putAll(rows);
  }
}
