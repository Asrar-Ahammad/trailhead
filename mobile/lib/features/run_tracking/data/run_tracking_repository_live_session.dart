import '../../stats/data/best_effort_cache.dart';
import 'package:latlong2/latlong.dart';
import 'package:isar/isar.dart';
import '../domain/run_tracking_use_case_session_metrics.dart';
import 'models/daily_steps_isar.dart';
import 'models/run_isar.dart';
import 'models/run_point_isar.dart';
import 'recorded_route_points.dart';

class LiveSessionRepository {
  LiveSessionRepository(this.isar);
  final Isar isar;

  Future<List<RunIsar>> unfinished() => isar.runIsars
      .filter()
      .statusEqualTo('running')
      .or()
      .statusEqualTo('paused')
      .sortByStartTime()
      .findAll();

  Future<void> save(RunIsar run) async {
    await isar.writeTxn(() => isar.runIsars.put(run));
  }

  Future<void> finalizeOrphans(Iterable<RunIsar> runs, DateTime now) async {
    await isar.writeTxn(() async {
      await BestEffortCache.invalidate(isar);
      await isar.runIsars.putAll(
        runs
            .map(
              (run) => run
                ..status = 'completed'
                ..endTime = now
                ..lastModifiedAt = now,
            )
            .toList(),
      );
    });
    await BestEffortCache.refresh(isar);
  }

  Future<List<LatLng>> readRoute(String id) async =>
      (await readRouteSeed(id)).points;

  Future<({List<LatLng> points, int sequence})> readRouteSeed(String id) async {
    final rows = await readRecordedRoute(isar, id);
    var sequence = 0;
    for (final row in rows) {
      if (row.sequence > sequence) sequence = row.sequence;
    }
    return (
      sequence: sequence,
      points: rows
          .map((point) => LatLng(point.lat!, point.lng!))
          .toList(growable: false),
    );
  }

  Future<int> lastSequence(String id) async {
    final point = await isar.runPointIsars
        .where()
        .clientRunIdEqualTo(id)
        .sortBySequenceDesc()
        .findFirst();
    return point?.sequence ?? 0;
  }

  Future<DateTime?> lastPointTime(String id) async {
    final point = await isar.runPointIsars
        .where()
        .clientRunIdEqualTo(id)
        .sortByTimestampDesc()
        .findFirst();
    return point?.timestamp;
  }

  Future<void> addPoint(RunPointIsar point) async {
    await isar.writeTxn(() => isar.runPointIsars.put(point));
  }

  Future<void> saveWeather(String id, double temp, double code) async {
    await _edit(id, (run) {
      run.weatherTemp = temp;
      run.weatherCode = code;
    });
  }

  Future<void> saveProgress(String id, SessionMetrics metrics) async {
    await _edit(id, (run) {
      if (run.status != 'completed') _setMetrics(run, metrics);
    });
  }

  Future<void> setStatus(
    String? id,
    String status, {
    double? distance,
    int? duration,
  }) async {
    await _edit(id, (run) {
      if (run.status == 'completed') return;
      run.status = status;
      if (distance != null) run.distanceM = distance;
      if (duration != null) run.durationS = duration;
    });
  }

  Future<RunIsar?> complete(
    String? id,
    SessionMetrics metrics,
    DateTime now,
    String? shoeId,
  ) => _edit(id, (run) {
    _setMetrics(run, metrics);
    run
      ..status = 'completed'
      ..endTime = now
      ..clientShoeId = shoeId
      ..lastModifiedAt = now;
  });

  void _setMetrics(RunIsar run, SessionMetrics metrics) {
    run
      ..distanceM = metrics.distance
      ..durationS = metrics.duration
      ..stepCount = metrics.steps
      ..elevationGainM = metrics.elevation
      ..caloriesKcal = metrics.calories
      ..avgStrideLengthM = metrics.stride
      ..avgCadenceSpm = metrics.cadence
      ..avgPaceSPerKm = metrics.pace;
  }

  Future<RunIsar?> _edit(String? id, void Function(RunIsar) apply) {
    if (id == null) return Future.value(null);
    return isar.writeTxn(() async {
      final run = await isar.runIsars
          .where()
          .clientRunIdEqualTo(id)
          .findFirst();
      if (run == null) return null;
      final wasCompleted = run.status == 'completed';
      apply(run);
      if (!wasCompleted && run.status == 'completed') {
        await BestEffortCache.invalidate(isar, runId: run.id);
      }
      await isar.runIsars.put(run);
      return run;
    });
  }

  Future<void> discard(String id) => isar.writeTxn(() async {
    await isar.runIsars.where().clientRunIdEqualTo(id).deleteAll();
    await isar.runPointIsars.where().clientRunIdEqualTo(id).deleteAll();
  });

  Future<void> addDailySteps(DateTime now, int delta) => isar.writeTxn(
    () async {
      final key = now.toIso8601String().split('T').first;
      final record =
          await isar.dailyStepsIsars.filter().dateKeyEqualTo(key).findFirst() ??
          (DailyStepsIsar()..dateKey = key);
      final hours = record.hourlySteps.length == 24
          ? record.hourlySteps.toList()
          : List<int>.filled(24, 0);
      hours[now.hour] += delta;
      record
        ..steps += delta
        ..hourlySteps = hours
        ..lastUpdated = now;
      await isar.dailyStepsIsars.put(record);
    },
  );
}
