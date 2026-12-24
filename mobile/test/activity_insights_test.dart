import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/activity_insights.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

RunIsar makeActivity({
  required String id,
  required DateTime startTime,
  required double distanceM,
  required int durationS,
  String activityType = 'run',
  String status = 'completed',
}) => RunIsar()
  ..clientRunId = id
  ..startTime = startTime
  ..distanceM = distanceM
  ..durationS = durationS
  ..activityType = activityType
  ..status = status;

void main() {
  test('detectPaceAnomalies handles empty, small history, and MAD outliers', () {
    expect(ActivityInsightEngine.detectPaceAnomalies(const []), isEmpty);
    expect(
      ActivityInsightEngine.detectPaceAnomalies([
        makeActivity(
          id: '1',
          startTime: DateTime(2026, 3, 1),
          distanceM: 5000,
          durationS: 1500,
        ),
        makeActivity(
          id: '2',
          startTime: DateTime(2026, 3, 2),
          distanceM: 5000,
          durationS: 2500,
        ),
      ]),
      isEmpty,
    );

    final history = [
      for (var i = 0; i < 6; i++)
        makeActivity(
          id: 'normal-$i',
          startTime: DateTime(2026, 3, 1 + i),
          distanceM: 5000,
          durationS: 1500 + (i.isEven ? 10 : -10),
        ),
      makeActivity(
        id: 'outlier',
        startTime: DateTime(2026, 3, 10),
        distanceM: 5000,
        durationS: 2400, // 8:00/km vs ~5:00/km
      ),
    ];

    final anomalies = ActivityInsightEngine.detectPaceAnomalies(history);
    expect(anomalies.map((r) => r.clientRunId), ['outlier']);
  });

  test('findSimilarActivities matches by activity type and canonical metres', () {
    final target = makeActivity(
      id: 'target',
      startTime: DateTime(2026, 3, 10),
      distanceM: 5000,
      durationS: 1500,
    );
    final history = [
      target,
      makeActivity(
        id: 'walk-5k',
        startTime: DateTime(2026, 3, 9),
        distanceM: 5000,
        durationS: 3000,
        activityType: 'walk',
      ),
      makeActivity(
        id: 'run-10k',
        startTime: DateTime(2026, 3, 8),
        distanceM: 10000,
        durationS: 3200,
      ),
      makeActivity(
        id: 'run-5.1k',
        startTime: DateTime(2026, 3, 7),
        distanceM: 5100,
        durationS: 1550,
      ),
      makeActivity(
        id: 'run-4.8k',
        startTime: DateTime(2026, 3, 6),
        distanceM: 4800,
        durationS: 1450,
      ),
    ];

    final similar = ActivityInsightEngine.findSimilarActivities(
      target,
      history,
      limit: 2,
    );
    expect(similar.map((r) => r.clientRunId), ['run-5.1k', 'run-4.8k']);
  });

  test('morningVsEveningPattern requires >= 3 each and avoids causation', () {
    final tooFew = [
      for (var i = 0; i < 2; i++)
        makeActivity(
          id: 'am-$i',
          startTime: DateTime(2026, 3, 1 + i, 7),
          distanceM: 5000,
          durationS: 1500,
        ),
      for (var i = 0; i < 3; i++)
        makeActivity(
          id: 'pm-$i',
          startTime: DateTime(2026, 3, 1 + i, 19),
          distanceM: 5000,
          durationS: 1650,
        ),
    ];
    expect(ActivityInsightEngine.morningVsEveningPattern(tooFew), isNull);

    final enough = [
      ...tooFew,
      makeActivity(
        id: 'am-2',
        startTime: DateTime(2026, 3, 4, 8),
        distanceM: 5000,
        durationS: 1500,
      ),
    ];
    final insight = ActivityInsightEngine.morningVsEveningPattern(
      enough,
      generatedAt: DateTime(2026, 3, 10),
    )!;
    expect(insight.sampleSize, 6);
    expect(insight.evidenceActivityIds, hasLength(6));
    expect(insight.description.toLowerCase(), contains('does not imply causation'));
    expect(insight.dismissed, isFalse);
  });

  test('buildWeeklyInsights returns insights with sample sizes and evidence IDs', () {
    final now = DateTime(2026, 3, 12, 12);
    final activities = [
      for (var i = 0; i < 3; i++)
        makeActivity(
          id: 'am-$i',
          startTime: DateTime(2026, 3, 11 - i, 7),
          distanceM: 5000,
          durationS: 1500,
        ),
      for (var i = 0; i < 3; i++)
        makeActivity(
          id: 'pm-$i',
          startTime: DateTime(2026, 3, 8 - i, 19),
          distanceM: 5000,
          durationS: 1620,
        ),
      makeActivity(
        id: 'slow-outlier',
        startTime: DateTime(2026, 3, 1, 9),
        distanceM: 5000,
        durationS: 2700,
      ),
    ];

    final insights = ActivityInsightEngine.buildWeeklyInsights(
      activities,
      now: now,
    );
    expect(insights, isNotEmpty);
    for (final insight in insights) {
      expect(insight.sampleSize, greaterThan(0));
      expect(insight.evidenceActivityIds, isNotEmpty);
      expect(insight.confidence, inInclusiveRange(0.0, 1.0));
      expect(insight.expiresAt, isNotNull);
    }
    expect(insights.map((i) => i.type), contains('weekly_summary'));
    expect(insights.map((i) => i.type), contains('time_of_day_pattern'));
    expect(insights.map((i) => i.type), contains('pace_anomaly'));
  });
}
