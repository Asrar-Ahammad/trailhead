import '../../history/domain/history_use_case_elevation_gain.dart';
import '../../run_tracking/domain/run_tracking_use_case_calculations.dart';

typedef ParsedGpxPoint = ({
  double lat,
  double lng,
  double? elevation,
  DateTime? timestamp,
  double? speed,
  int? cadence,
  int sequence,
});

typedef ParsedGpxActivity = ({
  String title,
  String activityType,
  DateTime startTime,
  DateTime endTime,
  double distanceM,
  int durationS,
  double? avgPaceSPerKm,
  double? elevationGainM,
  double? avgCadenceSpm,
  List<ParsedGpxPoint> points,
});

final _gpxRootPattern = RegExp(r'<(?:\w+:)?gpx\b', caseSensitive: false);
final _trkBlockPattern = RegExp(
  r'<(?:\w+:)?trk\b[^>]*>([\s\S]*?)<\/(?:\w+:)?trk>',
  caseSensitive: false,
);
final _trksegBlockPattern = RegExp(
  r'<(?:\w+:)?trkseg\b[^>]*>([\s\S]*?)<\/(?:\w+:)?trkseg>',
  caseSensitive: false,
);
final _rteBlockPattern = RegExp(
  r'<(?:\w+:)?rte\b[^>]*>([\s\S]*?)<\/(?:\w+:)?rte>',
  caseSensitive: false,
);
final _metadataBlockPattern = RegExp(
  r'<(?:\w+:)?metadata\b[^>]*>([\s\S]*?)<\/(?:\w+:)?metadata>',
  caseSensitive: false,
);
final _nameTagPattern = RegExp(
  r'<(?:\w+:)?name\b[^>]*>([\s\S]*?)<\/(?:\w+:)?name>',
  caseSensitive: false,
);
final _typeTagPattern = RegExp(
  r'<(?:\w+:)?type\b[^>]*>([\s\S]*?)<\/(?:\w+:)?type>',
  caseSensitive: false,
);
final _timeTagPattern = RegExp(
  r'<(?:\w+:)?time\b[^>]*>([\s\S]*?)<\/(?:\w+:)?time>',
  caseSensitive: false,
);
final _eleTagPattern = RegExp(
  r'<(?:\w+:)?ele\b[^>]*>([\s\S]*?)<\/(?:\w+:)?ele>',
  caseSensitive: false,
);
final _cadenceTagPattern = RegExp(
  r'<(?:\w+:)?cad(?:ence)?\b[^>]*>([\s\S]*?)<\/(?:\w+:)?cad(?:ence)?>',
  caseSensitive: false,
);
final _trkptTagPattern = RegExp(
  r'<(?:\w+:)?trkpt\b([^>]*?)(?:\/>|>([\s\S]*?)<\/(?:\w+:)?trkpt>)',
  caseSensitive: false,
);
final _rteptTagPattern = RegExp(
  r'<(?:\w+:)?rtept\b([^>]*?)(?:\/>|>([\s\S]*?)<\/(?:\w+:)?rtept>)',
  caseSensitive: false,
);
final _latAttrPattern = RegExp(r'''lat\s*=\s*["']([^"']+)["']''', caseSensitive: false);
final _lonAttrPattern = RegExp(r'''lon\s*=\s*["']([^"']+)["']''', caseSensitive: false);

/// Parses a GPX XML document into a [ParsedGpxActivity] with computed route metrics.
/// Throws [FormatException] when the file is not valid GPX or contains no track points.
ParsedGpxActivity parseGpxActivity(String xmlContent, {String? fallbackTitle}) {
  if (!_gpxRootPattern.hasMatch(xmlContent)) {
    throw const FormatException('File is not a valid GPX document.');
  }

  final rawPoints = _extractPoints(xmlContent);
  if (rawPoints.isEmpty) {
    throw const FormatException('GPX file contains no valid track points.');
  }

  final title = _extractTitle(xmlContent) ?? _cleanFallbackTitle(fallbackTitle) ?? 'Imported GPX Run';
  final activityType = _extractActivityType(xmlContent);
  final metadataTime = _extractMetadataTime(xmlContent);

  final points = <ParsedGpxPoint>[];
  double totalDistanceM = 0.0;
  int cadenceSum = 0;
  int cadenceCount = 0;

  for (var i = 0; i < rawPoints.length; i++) {
    final current = rawPoints[i];
    double? speed;
    if (i > 0 && !current.isSegmentStart) {
      final previous = rawPoints[i - 1];
      final segmentDistanceM = TrackingCalcs.calculateDistance(
        previous.lat,
        previous.lng,
        current.lat,
        current.lng,
      );
      totalDistanceM += segmentDistanceM;
      if (previous.timestamp != null && current.timestamp != null) {
        final deltaSeconds = current.timestamp!.difference(previous.timestamp!).inMilliseconds / 1000.0;
        if (deltaSeconds > 0) {
          speed = segmentDistanceM / deltaSeconds;
        }
      }
    }

    if (current.cadence != null && current.cadence! > 0) {
      cadenceSum += current.cadence!;
      cadenceCount++;
    }

    points.add((
      lat: current.lat,
      lng: current.lng,
      elevation: current.elevation,
      timestamp: current.timestamp,
      speed: speed,
      cadence: current.cadence,
      sequence: i,
    ));
  }

  final timedPoints = points.where((p) => p.timestamp != null).toList();
  final startTime = (timedPoints.isNotEmpty ? timedPoints.first.timestamp! : metadataTime ?? DateTime.now()).toLocal();
  final endTime = (timedPoints.length > 1 ? timedPoints.last.timestamp! : startTime).toLocal();
  final rawDurationS = endTime.difference(startTime).inSeconds;
  final durationS = rawDurationS > 0 ? rawDurationS : 0;

  final avgPaceSPerKm = durationS > 0 && TrackingCalcs.canCalculatePace(totalDistanceM)
      ? durationS / (totalDistanceM / 1000.0)
      : null;

  final elevationGainM = calculateElevationGain(
    points.map((p) => p.elevation).toList(growable: false),
  );
  final avgCadenceSpm = cadenceCount > 0 ? cadenceSum / cadenceCount : null;

  return (
    title: title,
    activityType: activityType,
    startTime: startTime,
    endTime: endTime,
    distanceM: totalDistanceM,
    durationS: durationS,
    avgPaceSPerKm: avgPaceSPerKm,
    elevationGainM: elevationGainM,
    avgCadenceSpm: avgCadenceSpm,
    points: points,
  );
}

typedef _RawGpxPoint = ({
  double lat,
  double lng,
  double? elevation,
  DateTime? timestamp,
  int? cadence,
  bool isSegmentStart,
});

List<_RawGpxPoint> _extractPoints(String xmlContent) {
  final trkSegs = _trksegBlockPattern.allMatches(xmlContent).toList();
  if (trkSegs.isNotEmpty) {
    return _extractSegmentedPoints(
      trkSegs.map((m) => m.group(1) ?? ''),
      _trkptTagPattern,
    );
  }

  final bareTrkPts = _trkptTagPattern.allMatches(xmlContent).toList();
  if (bareTrkPts.isNotEmpty) {
    return _extractPointsFromMatches(bareTrkPts, markFirstAsSegmentStart: false);
  }

  final rtes = _rteBlockPattern.allMatches(xmlContent).toList();
  if (rtes.isNotEmpty) {
    return _extractSegmentedPoints(
      rtes.map((m) => m.group(1) ?? ''),
      _rteptTagPattern,
    );
  }

  return _extractPointsFromMatches(
    _rteptTagPattern.allMatches(xmlContent),
    markFirstAsSegmentStart: false,
  );
}

List<_RawGpxPoint> _extractSegmentedPoints(
  Iterable<String> segments,
  RegExp pointPattern,
) {
  final points = <_RawGpxPoint>[];
  var hasPreviousSegment = false;
  for (final segment in segments) {
    final segmentPoints = _extractPointsFromMatches(
      pointPattern.allMatches(segment),
      markFirstAsSegmentStart: hasPreviousSegment,
    );
    if (segmentPoints.isNotEmpty) {
      points.addAll(segmentPoints);
      hasPreviousSegment = true;
    }
  }
  return points;
}

List<_RawGpxPoint> _extractPointsFromMatches(
  Iterable<RegExpMatch> matches, {
  required bool markFirstAsSegmentStart,
}) {
  final points = <_RawGpxPoint>[];
  for (final match in matches) {
    final attrs = match.group(1) ?? '';
    final body = match.group(2) ?? '';
    final latStr = _latAttrPattern.firstMatch(attrs)?.group(1);
    final lonStr = _lonAttrPattern.firstMatch(attrs)?.group(1);
    final lat = latStr != null ? double.tryParse(latStr) : null;
    final lng = lonStr != null ? double.tryParse(lonStr) : null;
    if (lat == null || lng == null || !lat.isFinite || !lng.isFinite) {
      continue;
    }

    final eleStr = _eleTagPattern.firstMatch(body)?.group(1)?.trim();
    final elevation = eleStr != null ? double.tryParse(eleStr) : null;

    final timeStr = _timeTagPattern.firstMatch(body)?.group(1)?.trim();
    final timestamp = timeStr != null ? DateTime.tryParse(timeStr)?.toLocal() : null;

    final cadStr = _cadenceTagPattern.firstMatch(body)?.group(1)?.trim();
    final cadence = cadStr != null ? int.tryParse(cadStr) : null;

    points.add((
      lat: lat,
      lng: lng,
      elevation: elevation != null && elevation.isFinite ? elevation : null,
      timestamp: timestamp,
      cadence: cadence,
      isSegmentStart: markFirstAsSegmentStart && points.isEmpty,
    ));
  }
  return points;
}

String? _extractTitle(String xmlContent) {
  final trkBody = _trkBlockPattern.firstMatch(xmlContent)?.group(1);
  final trkName = trkBody != null ? _extractTagText(_nameTagPattern, trkBody) : null;
  if (trkName != null && trkName.isNotEmpty) return trkName;

  final metaBody = _metadataBlockPattern.firstMatch(xmlContent)?.group(1);
  final metaName = metaBody != null ? _extractTagText(_nameTagPattern, metaBody) : null;
  if (metaName != null && metaName.isNotEmpty) return metaName;

  return null;
}

String _extractActivityType(String xmlContent) {
  final trkBody = _trkBlockPattern.firstMatch(xmlContent)?.group(1) ?? xmlContent;
  final rawType = _extractTagText(_typeTagPattern, trkBody)?.toLowerCase() ?? '';
  if (rawType.contains('walk') || rawType.contains('hike')) {
    return 'walk';
  }
  return 'run';
}

DateTime? _extractMetadataTime(String xmlContent) {
  final metaBody = _metadataBlockPattern.firstMatch(xmlContent)?.group(1);
  if (metaBody == null) return null;
  final timeStr = _extractTagText(_timeTagPattern, metaBody);
  return timeStr != null ? DateTime.tryParse(timeStr)?.toLocal() : null;
}

String? _extractTagText(RegExp pattern, String source) {
  final raw = pattern.firstMatch(source)?.group(1);
  if (raw == null) return null;
  final cleaned = _unescapeXml(raw.replaceAll(RegExp(r'<!\[CDATA\[([\s\S]*?)\]\]>'), r'$1')).trim();
  return cleaned.isEmpty ? null : cleaned;
}

String? _cleanFallbackTitle(String? fallbackTitle) {
  if (fallbackTitle == null) return null;
  final trimmed = fallbackTitle.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String _unescapeXml(String input) => input
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'");
