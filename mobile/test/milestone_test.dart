import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/activity_evidence.dart';
import 'package:trailhead_mobile/features/ai/domain/milestone.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

void main() {
  test('only newly crossed seven day thresholds qualify', () {
    RunIsar row(int day, double distance) => RunIsar()
      ..status = 'completed'
      ..activityType = 'walk'
      ..distanceM = distance
      ..durationS = 1800
      ..startTime = DateTime(2026, 1, day);
    expect(
      distanceMilestone(ActivityEvidence.build(row(10, 2000), [row(9, 3000)])!),
      contains('5 km of walking'),
    );
    expect(
      distanceMilestone(ActivityEvidence.build(row(10, 2000), [row(1, 3000)])!),
      isNull,
    );
    expect(
      distanceMilestone(ActivityEvidence.build(row(10, 2000), [row(9, 5000)])!),
      isNull,
    );
  });
}
