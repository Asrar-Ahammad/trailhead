import 'package:latlong2/latlong.dart';

enum HeatmapTimeRange {
  oneMonth('1M', 30),
  threeMonths('3M', 90),
  oneYear('1Y', 365),
  all('ALL', null);

  const HeatmapTimeRange(this.label, this.days);
  final String label;
  final int? days;
}

enum HeatmapActivityType {
  all('All'),
  run('Run'),
  walk('Walk');

  const HeatmapActivityType(this.label);
  final String label;
}

class HeatmapFilter {
  const HeatmapFilter({
    this.range = HeatmapTimeRange.all,
    this.activityType = HeatmapActivityType.all,
  });

  final HeatmapTimeRange range;
  final HeatmapActivityType activityType;

  HeatmapFilter copyWith({
    HeatmapTimeRange? range,
    HeatmapActivityType? activityType,
  }) => HeatmapFilter(
    range: range ?? this.range,
    activityType: activityType ?? this.activityType,
  );
}

class HeatmapRoute {
  const HeatmapRoute({
    required this.clientRunId,
    required this.activityType,
    required this.startTime,
    required this.distanceM,
    required this.durationS,
    this.avgPaceSPerKm,
    this.maxElevationM,
    required this.points,
    this.lastModifiedAt,
  });

  final String clientRunId;
  final String activityType;
  final DateTime? startTime;
  final double distanceM;
  final int durationS;
  final double? avgPaceSPerKm;
  final double? maxElevationM;
  final List<LatLng> points;
  final DateTime? lastModifiedAt;
}

/// Summary of all filtered activities passing near a tapped route corridor.
class HeatmapRouteMatch {
  const HeatmapRouteMatch({
    required this.runIds,
    required this.totalDistanceM,
    required this.longestDistanceM,
    this.bestPaceSPerKm,
    this.maxElevationM,
  });

  final List<String> runIds;
  final double totalDistanceM;
  final double longestDistanceM;
  final double? bestPaceSPerKm;
  final double? maxElevationM;

  int get count => runIds.length;
}

/// A contiguous run of points sharing the same overlap frequency tier (0..3).
class HeatmapSegment {
  const HeatmapSegment({
    required this.points,
    required this.heatLevel,
    required this.runCount,
  });

  final List<LatLng> points;

  /// 0 = cool (1 run), 1 = warm (2-3), 2 = hot (4-6), 3 = blazing (7+).
  final int heatLevel;
  final int runCount;
}

class HeatmapData {
  const HeatmapData({
    required this.segments,
    required this.routeCount,
    required this.totalDistanceM,
    required this.maxRunCount,
    this.minLat,
    this.maxLat,
    this.minLng,
    this.maxLng,
  });

  static const empty = HeatmapData(
    segments: [],
    routeCount: 0,
    totalDistanceM: 0,
    maxRunCount: 0,
  );

  final List<HeatmapSegment> segments;
  final int routeCount;
  final double totalDistanceM;
  final int maxRunCount;
  final double? minLat;
  final double? maxLat;
  final double? minLng;
  final double? maxLng;

  bool get isEmpty => segments.isEmpty;
  bool get hasBounds =>
      minLat != null && maxLat != null && minLng != null && maxLng != null;
}
