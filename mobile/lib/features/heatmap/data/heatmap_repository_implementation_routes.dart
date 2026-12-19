import 'dart:isolate';
import 'package:isar/isar.dart';
import 'package:latlong2/latlong.dart';
import '../../history/domain/history_use_case_route_analytics.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../../run_tracking/data/models/run_point_isar.dart';
import '../domain/heatmap_entity_route.dart';
import '../domain/heatmap_repository_routes.dart';
import '../domain/heatmap_use_case_build_heatmap.dart';

const double _simplifyToleranceMeters = 10.0;

/// Top-level isolate runner so `this` (and its non-sendable [Isar] handle)
/// can never be captured in the isolate closure.
Future<List<List<(double, double)>>> _simplifyBatchInIsolate(
  List<List<(double, double)>> rawBatch,
) => Isolate.run(
  () => [
    for (final raw in rawBatch)
      [
        for (final p in simplifyPolyline(
          [for (final pair in raw) LatLng(pair.$1, pair.$2)],
          toleranceMeters: _simplifyToleranceMeters,
        ))
          (p.latitude, p.longitude),
      ],
  ],
);

class HeatmapRepositoryImplementation implements HeatmapRepository {
  HeatmapRepositoryImplementation(this._isar);

  final Isar _isar;
  final Map<String, ({DateTime? modifiedAt, HeatmapRoute route})> _cache = {};

  static const int _queryBatchSize = 12;

  @override
  Future<List<HeatmapRoute>> loadRoutes() async {
    final runs = await _isar.runIsars
        .where()
        .sortByStartTimeDesc()
        .findAll();

    final liveIds = <String>{};
    final toLoad = <RunIsar>[];

    for (final run in runs) {
      final runId = run.clientRunId;
      if (runId == null || runId.isEmpty) continue;
      liveIds.add(runId);

      final cached = _cache[runId];
      if (cached == null || cached.modifiedAt != run.lastModifiedAt) {
        toLoad.add(run);
      }
    }

    // Batch Isar queries in parallel and simplify on a background isolate
    // so large route histories never block UI frames.
    for (var i = 0; i < toLoad.length; i += _queryBatchSize) {
      final batch = toLoad.sublist(
        i,
        (i + _queryBatchSize).clamp(0, toLoad.length),
      );
      final loadedBatch = await Future.wait(
        batch.map(
          (run) => _readCoordsAndElevation(
            run.clientRunId!,
            storedElevation: run.elevationGainM,
          ),
        ),
      );
      final simplifiedBatch = await _simplifyBatchInIsolate([
        for (final item in loadedBatch) item.coords,
      ]);

      for (var j = 0; j < batch.length; j++) {
        final run = batch[j];
        final runId = run.clientRunId!;
        final points = [
          for (final pair in simplifiedBatch[j]) LatLng(pair.$1, pair.$2),
        ];
        final route = HeatmapRoute(
          clientRunId: runId,
          activityType: run.activityType ?? 'run',
          startTime: run.startTime,
          distanceM: run.distanceM ?? 0,
          durationS: run.durationS ?? 0,
          avgPaceSPerKm: run.avgPaceSPerKm,
          maxElevationM: loadedBatch[j].maxElevationM,
          points: points,
          lastModifiedAt: run.lastModifiedAt,
        );
        _cache[runId] = (modifiedAt: run.lastModifiedAt, route: route);
      }
    }

    _cache.removeWhere((id, _) => !liveIds.contains(id));

    return [
      for (final run in runs)
        if (run.clientRunId != null &&
            (_cache[run.clientRunId!]?.route.points.length ?? 0) >= 2)
          _cache[run.clientRunId!]!.route,
    ];
  }

  Future<({List<(double, double)> coords, double? maxElevationM})>
  _readCoordsAndElevation(String runId, {double? storedElevation}) async {
    final rawPoints = await _isar.runPointIsars
        .filter()
        .clientRunIdEqualTo(runId)
        .sortBySequence()
        .findAll();

    final coords = <(double, double)>[];
    var hasElevation = false;
    final metricPoints = <RouteMetricPoint>[];

    for (final point in rawPoints) {
      if (point.elevation != null) hasElevation = true;
      metricPoints.add((
        lat: point.lat,
        lng: point.lng,
        timestamp: point.timestamp,
        speed: point.speed,
        elevation: point.elevation,
        cadence: point.cadence,
        isPaused: point.isPaused,
      ));

      if (point.isPaused) continue;
      final lat = point.lat;
      final lng = point.lng;
      if (lat == null || lng == null || !lat.isFinite || !lng.isFinite) {
        continue;
      }
      if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
      coords.add((lat, lng));
    }

    double? maxElevationM;
    if (hasElevation) {
      final computed = analyzeRoute(
        metricPoints,
        storedElevation: storedElevation,
      ).maxElevation;
      if (computed > -9999 && computed.isFinite) {
        maxElevationM = computed;
      }
    }

    return (coords: coords, maxElevationM: maxElevationM);
  }

  @override
  Future<List<RunIsar>> loadRunsByIds(List<String> clientRunIds) async {
    if (clientRunIds.isEmpty) return const [];
    final idSet = clientRunIds.toSet();
    final runs = await _isar.runIsars.where().sortByStartTimeDesc().findAll();
    return runs
        .where(
          (run) => run.clientRunId != null && idSet.contains(run.clientRunId),
        )
        .toList();
  }
}
