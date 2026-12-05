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

final _trkBlockPattern = RegExp(r'<trk\b[^>]*>([\s\S]*?)<\/trk>', caseSensitive: false);
final _metadataBlockPattern = RegExp(
  r'<metadata\b[^>]*>([\s\S]*?)<\/metadata>',
  caseSensitive: false,
);
final _nameTagPattern = RegExp(r'<name\b[^>]*>([\s\S]*?)<\/name>', caseSensitive: false);
final _typeTagPattern = RegExp(r'<type\b[^>]*>([\s\S]*?)<\/type>', caseSensitive: false);
final _timeTagPattern = RegExp(r'<time\b[^>]*>([\s\S]*?)<\/time>', caseSensitive: false);
final _eleTagPattern = RegExp(r'<ele\b[^>]*>([\s\S]*?)<\/ele>', caseSensitive: false);
final _cadenceTagPattern = RegExp(
  r'<(?:\w+:)?cad(?:ence)?\b[^>]*>([\s\S]*?)<\/(?:\w+:)?cad(?:ence)?>',
  caseSensitive: false,
);
final _trkptTagPattern = RegExp(
  r'<trkpt\b([^>]*?)(?:\/>|>([\s\S]*?)<\/trkpt>)',
  caseSensitive: false,
);
final _rteptTagPattern = RegExp(
  r'<rtept\b([^>]*?)(?:\/>|>([\s\S]*?)<\/rtept>)',
  caseSensitive: false,
);
final _latAttrPattern = RegExp(r'''lat\s*=\s*["']([^"']+)["']''', caseSensitive: false);
final _lonAttrPattern = RegExp(r'''lon\s*=\s*["']([^"']+)["']''', caseSensitive: false);

/// Parses a GPX XML document into a [ParsedGpxActivity] with computed route metrics.
/// Throws [FormatException] when the file is not valid GPX or contains no track points.
ParsedGpxActivity parseGpxActivity(String xmlContent, {String? fallbackTitle}) {
  if (!xmlContent.toLowerCase().contains('<gpx')) {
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
    if (i > 0) {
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

List<({double lat, double lng, double? elevation, DateTime? timestamp, int? cadence})> _extractPoints(
  String xmlContent,
) {
  var matches = _trkptTagPattern.allMatches(xmlContent).toList();
  if (matches.isEmpty) {
    matches = _rteptTagPattern.allMatches(xmlContent).toList();
  }

  final points = <({double lat, double lng, double? elevation, DateTime? timestamp, int? cadence})>[];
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
