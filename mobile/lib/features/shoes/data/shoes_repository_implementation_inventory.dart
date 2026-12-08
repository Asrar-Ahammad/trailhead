import 'dart:async';

import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../domain/shoes_repository_inventory.dart';
import 'models/shoe_isar.dart';

class ShoesRepositoryImplementation implements ShoesRepository {
  ShoesRepositoryImplementation(this.isar, [this.preferences]);
  final Isar isar;
  final SharedPreferences? preferences;
  final StreamController<void> _limitChanges = StreamController<void>.broadcast();

  @override
  Stream<List<ShoeGear>> watchAll() {
    late final StreamController<List<ShoeGear>> controller;
    StreamSubscription<void>? shoeSub;
    StreamSubscription<void>? runSub;
    StreamSubscription<void>? limitSub;

    var generation = 0;

    Future<void> emitCurrent() async {
      if (controller.isClosed) return;
      final currentGeneration = ++generation;
      try {
        final shoes = await _loadAllWithTotals();
        if (!controller.isClosed && currentGeneration == generation) {
          controller.add(shoes);
        }
      } catch (error, stackTrace) {
        if (!controller.isClosed && currentGeneration == generation) {
          controller.addError(error, stackTrace);
        }
      }
    }

    controller = StreamController<List<ShoeGear>>(
      onListen: () {
        emitCurrent();
        shoeSub = isar.shoeIsars.watchLazy().listen((_) => emitCurrent());
        runSub = isar.runIsars.watchLazy().listen((_) => emitCurrent());
        limitSub = _limitChanges.stream.listen((_) => emitCurrent());
      },
      onCancel: () async {
        await shoeSub?.cancel();
        await runSub?.cancel();
        await limitSub?.cancel();
      },
    );
    return controller.stream;
  }

  @override
  Future<List<ShoeGear>> getActiveShoes() async {
    final rows = await isar.shoeIsars
        .filter()
        .isActiveEqualTo(true)
        .sortByCreatedAtDesc()
        .findAll();
    final totals = await _loadCompletedRunTotalsByShoeId();
    return rows
        .map((row) => _toGear(row, computedDistanceM: totals[row.clientShoeId]))
        .toList(growable: false);
  }

  Future<List<ShoeGear>> _loadAllWithTotals() async {
    final rows = await isar.shoeIsars.where().sortByCreatedAtDesc().findAll();
    final totals = await _loadCompletedRunTotalsByShoeId();
    return rows
        .map((row) => _toGear(row, computedDistanceM: totals[row.clientShoeId]))
        .toList(growable: false);
  }

  Future<Map<String, double>> _loadCompletedRunTotalsByShoeId() async {
    final runs = await isar.runIsars
        .filter()
        .statusEqualTo('completed')
        .findAll();
    final totals = <String, double>{};
    for (final run in runs) {
      final shoeId = run.clientShoeId;
      if (shoeId == null || shoeId.isEmpty) continue;
      totals[shoeId] = (totals[shoeId] ?? 0.0) + (run.distanceM ?? 0.0);
    }
    return totals;
  }

  @override
  Future<ShoeGear> add(ShoeGear shoe) async {
    final row = _toRow(shoe);
    await isar.writeTxn(() => isar.shoeIsars.put(row));
    return _toGear(row);
  }

  @override
  Future<ShoeGear?> update(int id, ShoeGear Function(ShoeGear) change) =>
      isar.writeTxn(() async {
        final current = await isar.shoeIsars.get(id);
        if (current == null) return null;
        final updated = change(_toGear(current));
        await isar.shoeIsars.put(_toRow(updated));
        return updated;
      });

  @override
  Future<void> updateLimit(ShoeGear shoe, double limitKm) async {
    final key = _limitKey(shoe.clientShoeId, shoe.id);
    if (key != null && preferences != null) {
      await preferences!.setDouble(key, limitKm);
      if (!_limitChanges.isClosed) _limitChanges.add(null);
    }
  }

  @override
  Future<void> delete(int id) async {
    await isar.writeTxn(() => isar.shoeIsars.delete(id));
  }

  String? _limitKey(String? clientShoeId, int? id) {
    final token = (clientShoeId != null && clientShoeId.isNotEmpty)
        ? clientShoeId
        : id?.toString();
    return token == null ? null : 'shoe_limit_km_$token';
  }

  ShoeGear _toGear(ShoeIsar row, {double? computedDistanceM}) {
    final key = _limitKey(row.clientShoeId, row.id);
    final savedLimit = key == null ? null : preferences?.getDouble(key);
    return ShoeGear(
      id: row.id,
      clientShoeId: row.clientShoeId,
      name: row.name,
      brand: row.brand,
      imageUrl: row.imageUrl,
      distanceM: row.clientShoeId != null
          ? (computedDistanceM ?? 0.0)
          : row.distanceM,
      limitKm: (savedLimit != null && savedLimit > 0) ? savedLimit : 600.0,
      isActive: row.isActive,
      createdAt: row.createdAt,
    );
  }

  ShoeIsar _toRow(ShoeGear shoe) => ShoeIsar()
    ..id = shoe.id ?? Isar.autoIncrement
    ..clientShoeId = shoe.clientShoeId
    ..name = shoe.name
    ..brand = shoe.brand
    ..imageUrl = shoe.imageUrl
    ..distanceM = shoe.distanceM
    ..isActive = shoe.isActive
    ..createdAt = shoe.createdAt;
}
