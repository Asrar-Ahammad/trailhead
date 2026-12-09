import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_point_isar.dart';
import 'package:trailhead_mobile/features/stats/domain/stats_use_case_best_efforts.dart';
import 'package:trailhead_mobile/features/stats/domain/stats_use_case_record_time.dart';

RunIsar _completedRun({
  required String id,
  required DateTime start,
  required double distanceM,
  required int durationS,
  double elevationGainM = 0,
  String activityType = 'run',
}) {
  return RunIsar()
    ..clientRunId = id
    ..status = 'completed'
    ..startTime = start
    ..distanceM = distanceM
    ..durationS = durationS
    ..elevationGainM = elevationGainM
    ..activityType = activityType;
}

List<RunPointIsar> _straightTrack({
  required String runId,
  required DateTime start,
  required int count,
  required double metersPerStep,
  required int secondsPerStep,
}) {
  // ~111,111 m per degree of latitude
  final degPerStep = metersPerStep / 111111.0;
  return List.generate(count, (i) {
    return RunPointIsar()
      ..clientRunId = runId
      ..sequence = i
      ..lat = 12.9 + (i * degPerStep)
      ..lng = 77.5
      ..timestamp = start.add(Duration(seconds: i * secondsPerStep));
  });
}

void main() {
  group('computeAllBestEfforts', () {
    test('computes ranked sliding-window 1k and milestone records', () {
      final t1 = DateTime(2026, 12, 1, 7, 0);
      final t2 = DateTime(2026, 12, 5, 7, 0);

      final runFast = _completedRun(
        id: 'run-fast',
        start: t1,
        distanceM: 1200,
        durationS: 300,
        elevationGainM: 35,
      );
      final runSlow = _completedRun(
        id: 'run-slow',
        start: t2,
        distanceM: 2000,
        durationS: 600,
        elevationGainM: 80,
      );

      final points = {
        'run-fast': _straightTrack(
          runId: 'run-fast',
          start: t1,
          count: 13,
          metersPerStep: 100,
          secondsPerStep: 25, // 250s per km
        ),
        'run-slow': _straightTrack(
          runId: 'run-slow',
          start: t2,
          count: 21,
          metersPerStep: 100,
          secondsPerStep: 30, // 300s per km
        ),
      };

      final records = computeAllBestEfforts(
        runs: [runFast, runSlow],
        pointsByRunId: points,
      );

      final oneK = records.where((r) => r.category == '1k').toList();
      expect(oneK.length, 2);
      expect(oneK[0].runId, 'run-fast');
      expect(oneK[0].rank, 1);
      expect(oneK[0].value, closeTo(250, 2));
      expect(oneK[1].runId, 'run-slow');
      expect(oneK[1].rank, 2);
      expect(oneK[1].value, closeTo(300, 2));

      final longest = records.where((r) => r.category == 'longest_run').toList();
      expect(longest.first.runId, 'run-slow');
      expect(longest.first.rank, 1);
      expect(longest.first.value, 2000);

      final maxElev = records.where((r) => r.category == 'max_elevation').toList();
      expect(maxElev.first.runId, 'run-slow');
      expect(maxElev.first.value, 80);
    });

    test('excludes walks from distance time benchmarks but keeps milestones', () {
      final t = DateTime(2026, 12, 6, 8, 0);
      final walk = _completedRun(
        id: 'walk-1',
        start: t,
        distanceM: 3000,
        durationS: 1800,
        activityType: 'walk',
      );

      final records = computeAllBestEfforts(
        runs: [walk],
        pointsByRunId: const {},
      );

      expect(records.where((r) => r.category == '1k'), isEmpty);
      expect(records.where((r) => r.category == 'longest_run').length, 1);
    });

    test('uses peak point elevation for max_elevation when available', () {
      final t = DateTime(2026, 12, 8, 7, 0);
      final run = _completedRun(
        id: 'run-elev',
        start: t,
        distanceM: 1000,
        durationS: 360,
        elevationGainM: 15,
      );
      final pts = _straightTrack(
        runId: 'run-elev',
        start: t,
        count: 3,
        metersPerStep: 100,
        secondsPerStep: 30,
      );
      pts[0].elevation = 510;
      pts[1].elevation = 548;
      pts[2].elevation = 525;

      final records = computeAllBestEfforts(
        runs: [run],
        pointsByRunId: {'run-elev': pts},
      );

      final maxElev = records.where((r) => r.category == 'max_elevation').toList();
      expect(maxElev.length, 1);
      expect(maxElev.first.value, 548);
    });
  });

  group('parseRecordTime', () {
    test('supports hours, minutes, and seconds', () {
      expect(parseRecordTime('45', '30', hours: '1'), 3600 + 45 * 60 + 30);
      expect(parseRecordTime('22', '15'), 22 * 60 + 15);
      expect(
        () => parseRecordTime('0', '0', hours: '0'),
        throwsFormatException,
      );
      expect(() => parseRecordTime('60', '0'), throwsFormatException);
    });
  });
}
