import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/you/domain/you_repository_gpx_import.dart';
import 'package:trailhead_mobile/features/you/domain/you_use_case_import_gpx.dart';
import 'package:trailhead_mobile/features/you/domain/you_use_case_parse_gpx.dart';
import 'package:trailhead_mobile/features/you/state_management/you_bloc_activity_actions.dart';

class _FakeGpxImportRepository implements YouGpxImportRepository {
  _FakeGpxImportRepository(this.handler);

  final Future<YouGpxImportSummary> Function(List<String> filePaths) handler;

  @override
  Future<YouGpxImportSummary> importGpxFiles(List<String> filePaths) =>
      handler(filePaths);
}

void main() {
  group('parseGpxActivity', () {
    test('parses track points, metadata, pace, elevation, and cadence', () {
      const gpx = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" creator="Trailhead">
  <trk>
    <name>Morning &amp; Tempo</name>
    <type>running</type>
    <trkseg>
      <trkpt lat="12.9716" lon="77.5946">
        <ele>900.0</ele>
        <time>2026-12-01T06:00:00Z</time>
        <extensions><gpxtpx:cad>170</gpxtpx:cad></extensions>
      </trkpt>
      <trkpt lat="12.9726" lon="77.5946">
        <ele>905.0</ele>
        <time>2026-12-01T06:01:00Z</time>
        <extensions><gpxtpx:cad>174</gpxtpx:cad></extensions>
      </trkpt>
      <trkpt lat="12.9736" lon="77.5946">
        <ele>910.0</ele>
        <time>2026-12-01T06:02:00Z</time>
        <extensions><gpxtpx:cad>172</gpxtpx:cad></extensions>
      </trkpt>
    </trkseg>
  </trk>
</gpx>
''';

      final parsed = parseGpxActivity(gpx);

      expect(parsed.title, 'Morning & Tempo');
      expect(parsed.activityType, 'run');
      expect(parsed.points.length, 3);
      expect(parsed.durationS, 120);
      expect(parsed.distanceM, greaterThan(200));
      expect(parsed.avgPaceSPerKm, isNotNull);
      expect(parsed.elevationGainM, isNotNull);
      expect(parsed.avgCadenceSpm, closeTo(172.0, 0.01));
      expect(parsed.points[1].speed, isNotNull);
      expect(parsed.points[2].sequence, 2);
    });

    test('falls back to rtept, walk type, and fallbackTitle', () {
      const gpx = '''
<gpx version="1.1">
  <metadata><time>2026-12-02T07:30:00Z</time></metadata>
  <trk><type>Walking</type></trk>
  <rte>
    <rtept lat="37.7749" lon="-122.4194"/>
    <rtept lat="37.7759" lon="-122.4194"/>
  </rte>
</gpx>
''';

      final parsed = parseGpxActivity(gpx, fallbackTitle: 'Evening Stroll');

      expect(parsed.title, 'Evening Stroll');
      expect(parsed.activityType, 'walk');
      expect(parsed.points.length, 2);
      expect(parsed.distanceM, greaterThan(100));
      expect(parsed.durationS, 0);
      expect(parsed.avgPaceSPerKm, isNull);
    });

    test('throws FormatException for non-GPX or empty track', () {
      expect(() => parseGpxActivity('<html></html>'), throwsFormatException);
      expect(
        () => parseGpxActivity('<gpx version="1.1"><trk></trk></gpx>'),
        throwsFormatException,
      );
    });
  });

  group('YouBloc GPX import', () {
    test('emits importing then importMessage on success', () async {
      final bloc = YouBloc(
        (_) async {},
        ImportGpxActivities(
          _FakeGpxImportRepository(
            (paths) async => (importedCount: paths.length, failedFiles: <String>[]),
          ),
        ),
      );

      bloc.add(const ImportGpxActivitiesEvent(['/tmp/a.gpx', '/tmp/b.gpx']));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          predicate<YouState>((s) => s.importing == true && s.importMessage == null),
          predicate<YouState>(
            (s) =>
                s.importing == false &&
                s.importMessage == 'Imported 2 GPX activities.' &&
                s.error == null,
          ),
        ]),
      );
      await bloc.close();
    });

    test('emits error when no files could be imported', () async {
      final bloc = YouBloc(
        (_) async {},
        ImportGpxActivities(
          _FakeGpxImportRepository(
            (_) async => (importedCount: 0, failedFiles: ['bad.gpx']),
          ),
        ),
      );

      bloc.add(const ImportGpxActivitiesEvent(['/tmp/bad.gpx']));
      await expectLater(
        bloc.stream,
        emitsInOrder([
          predicate<YouState>((s) => s.importing == true),
          predicate<YouState>(
            (s) => s.importing == false && s.error == 'Could not import bad.gpx.',
          ),
        ]),
      );
      await bloc.close();
    });
  });
}
