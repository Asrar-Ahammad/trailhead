import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/training_insights.dart';
import 'package:trailhead_mobile/features/ai/domain/training_plan.dart';
import 'package:trailhead_mobile/features/ai/presentation/report_screen.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

RunIsar row(
  String id,
  DateTime date, {
  String type = 'run',
  int seconds = 1200,
}) => RunIsar()
  ..status = 'completed'
  ..clientRunId = id
  ..activityType = type
  ..startTime = date
  ..durationS = seconds
  ..distanceM = 3000;
void main() {
  final now = DateTime(2028, 3, 1, 12);
  final a = row('a', day(now, -1));
  final b = row('b', day(now, -2));
  final plan = TrainingPlan.create(
    goal: '5 km',
    activity: 'Run',
    experience: 'New',
    minutes: 20,
    start: day(now, -5),
    target: day(now, 10),
    weekdays: {1, 2, 4, 5, 6, 7},
  );
  test('workload uses prior median and requires enough sessions', () {
    final rows = [
      row('long', day(now, -1), seconds: 2400),
      for (var i = 1; i <= 3; i++) row('past$i', DateTime(2028, 1, i)),
    ];
    String? summary() =>
        TrainingReport(rows, now, 'Run', monthly: true).workload;
    expect(summary(), contains('40 min vs 60 min (-33%)'));
    expect(summary(), contains('20.0 min: 1'));
    rows.removeLast();
    expect(summary(), isNull);
  });
  test('leap month, weighted pace, duplicates and incomplete sessions', () {
    final report = TrainingReport(
      [
        a,
        a,
        b..distanceM = 1000,
        row('c', now),
        row('d', DateTime(2028, 1, 31)),
        row('e', day(now, -2), type: 'walk'),
        row('f', day(now, -3))..status = 'paused',
      ],
      now,
      'Run',
      monthly: true,
    );
    expect(report.current.activeDays, 2);
    expect(report.current.pace, '10:00/km');
    expect(report.previous.rows.length, 1);
    expect(report.current.rows.length, 2);
  });
  test('previous Monday through Sunday across year boundary', () {
    final r = TrainingReport([], DateTime(2026, 1, 5), 'Walk', monthly: false);
    expect(r.from, DateTime(2025, 12, 29));
    expect(r.until, DateTime(2026, 1, 5));
  });
  test(
    'high effort review never changes schedule and excludes short or wrong type matches',
    () async {
      final review = await PlanReview.build(
        plan,
        [
          a,
          row('short', day(now, -2), seconds: 300),
          row('walk', day(now, -2), type: 'walk'),
        ],
        now,
        (id) async => {'Effort': 4},
      );
      expect(review.matches, {'2028-02-29'});
      expect(review.reason, contains('effort'));
      expect(plan.sessions.values.any((v) => v), false);
    },
  );
  test('discomfort takes priority, no raw notes in UI', () async {
    final review = await PlanReview.build(
      plan,
      [a],
      now,
      (id) async => {'discomfort': true, 'notes': 'private'},
    );
    expect(review.reason, contains('Discomfort'));
    expect(review.reason, isNot(contains('private')));
  });
  test('optional rest preserves original schedule and past sessions', () async {
    final review = await PlanReview.build(plan, [], now, (id) async => {});
    final date = review.suggestedRest(plan, now)!;
    expect(DateTime.parse(date).isAfter(now), isTrue);
    final adjusted = review.acceptRest(plan, now, date);
    expect(adjusted.sessions.length, plan.sessions.length - 1);
    expect(plan.sessions.containsKey(date), isTrue);
    expect(review.suggestedRest(plan.revise(paused: true), now), isNull);
    expect(() => review.acceptRest(plan, day(now, 12), date), throwsStateError);
  });
  test('missed days never increase load', () async {
    expect(
      (await PlanReview.build(plan, [], now, (id) async => {})).reason,
      contains('unconfirmed'),
    );
    expect(plan.minutes, 20);
  });
  testWidgets(
    'reports switch period and activity at large text without reloading',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      int calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(extensions: const [AppColors.dark]),
          home: MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              textScaler: TextScaler.linear(1.8),
            ),
            child: ReportScreen(
              source: () async {
                calls++;
                return [
                  row(
                    'last',
                    DateTime(DateTime.now().year, DateTime.now().month, 0),
                    type: 'walk',
                  ),
                ];
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in ['Last month', 'Walk']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('3.00 km'), findsOneWidget);
      expect(calls, 1);
    },
  );
}
