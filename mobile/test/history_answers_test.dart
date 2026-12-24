import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/chat/domain/history_answers.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

void main() {
  final now = DateTime(2026, 1, 5, 12);
  final rows = [
    for (int i = 0; i < 7; i++)
      RunIsar()
        ..status = 'completed'
        ..clientRunId = '$i'
        ..startTime = DateTime(2026, 1, 5 - i, 10)
        ..activityType = i == 1 ? 'walk' : 'run'
        ..distanceM = 5000
        ..durationS = 1800 + i * 60,
  ];
  test('calendar rollovers and walks are separate', () {
    expect(
      HistoryAnswers.answer('compare last month and this month', rows, now),
      contains('Last month · 2 runs'),
    );
    expect(
      HistoryAnswers.answer('walk this month', rows, now),
      contains('1 walk · 5.00 km'),
    );
    expect(
      HistoryAnswers.answer('pace last week', rows, now),
      contains('5 runs'),
    );
  });
  test('fastest comparable run, deduplication and missing distances', () {
    expect(
      HistoryAnswers.answer('fastest 5k', rows, now),
      contains('06:00/km'),
    );
    expect(
      HistoryAnswers.answer('last 10k', rows, now),
      contains('No complete'),
    );
    expect(
      HistoryAnswers.answer('compare my last five runs', [
        rows.first,
        ...rows,
      ], now).split('\n'),
      hasLength(6),
    );
  });
}
