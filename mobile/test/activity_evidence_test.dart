import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/activity_evidence.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

RunIsar activity(String id, int day, double metres, int seconds) => RunIsar()
  ..status = 'completed'
  ..clientRunId = id
  ..activityType = 'run'
  ..startTime = DateTime.utc(2026, 2, day)
  ..distanceM = metres
  ..durationS = seconds;
void main() {
  test('uses recorded time and weighted comparable prior activities only', () {
    final a = activity('current', 10, 5000, 1800)
      ..endTime = DateTime.utc(2026, 2, 10, 0, 35)
      ..title = 'PRIVATE';
    final prior = activity('a', 9, 4000, 1500);
    final evidence = ActivityEvidence.build(a, [
      prior,
      prior,
      activity('b', 8, 6000, 2400),
      activity('future', 11, 5000, 2000),
      activity('walk', 1, 5000, 3600)..activityType = 'walk',
      activity('past', -35, 5000, 2000),
    ])!;
    expect(evidence.values['referenceSecondsPerKm'], 390);
    expect(evidence.values['comparableCount'], 2);
    expect(evidence.values['elapsedSeconds'], 2100);
    expect(evidence.context, isNot(contains('PRIVATE')));
    expect(evidence.summary, contains('30 s/km faster'));
  });
  test('missing, invalid and incomplete records do not create pace claims', () {
    for (final d in [0.0, -1.0, double.nan, double.infinity]) {
      expect(ActivityEvidence.build(activity('x', 1, d, 100), []), isNull);
    }
    expect(
      ActivityEvidence.build(
        activity('x', 1, 5000, 123)..status = 'paused',
        [],
      ),
      isNull,
    );
  });
  test('rejects invented metrics and unknown evidence', () {
    final e = ActivityEvidence.build(activity('x', 1, 5000, 1800), [])!;
    for (final reply in [
      '{"highlight":2,"reflection":0}',
      '{"highlight":1,"reflection":0,"distance":100}',
      'World record',
    ]) {
      expect(e.validated(reply), isNull);
    }
    expect(e.validated('{"highlight":1,"reflection":0}'), contains('06:00/km'));
  });
}
