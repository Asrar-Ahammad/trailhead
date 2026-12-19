import 'package:isar/isar.dart';
import 'best_effort_cache.dart';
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
  Future<bool> hasBestEffortForRun(String id) async {
    await BestEffortCache.refresh(_isar);
    return _isar.personalRecordIsars
        .filter()
        .runIdEqualTo(id)
        .sourceEqualTo('best_effort')
        .isNotEmpty();
  }

  @override
  Stream<RecordGroup> watchRecords() => _isar.personalRecordIsars
      .where()
      .watch(fireImmediately: true)
      .map(_group);

  RecordGroup _group(List<PersonalRecordIsar> allRecords) {
    final bestEffort =
        allRecords
            .where((r) => r.source == 'best_effort')
            .map(_toDomain)
            .toList()
          ..sort((a, b) => a.rank.compareTo(b.rank));

    final manual =
        allRecords.where((r) => r.source == 'manual').map(_toDomain).toList()
          ..sort((a, b) => a.rank.compareTo(b.rank));

    return RecordGroup(bestEffort: bestEffort, manual: manual);
  }

  @override
  Future<void> recomputeBestEfforts({bool force = false}) async {
    if (force) {
      await _isar.writeTxn(() => BestEffortCache.invalidate(_isar, all: true));
    }
    await BestEffortCache.refresh(_isar);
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
