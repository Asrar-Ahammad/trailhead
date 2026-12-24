import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/predictions/domain/predictions_entity_race_predictions.dart';
import 'package:trailhead_mobile/features/predictions/domain/predictions_repository_race_predictions.dart';
import 'package:trailhead_mobile/features/predictions/domain/predictions_use_case_load_race_predictions.dart';

class _FakePredictionsRepository implements PredictionsRepository {
  _FakePredictionsRepository(this.runs);

  final List<PredictionRun> runs;
  PredictionRun? capturedBaseline;

  @override
  Future<List<PredictionRun>> loadRecentRuns({required int limit}) async => runs;

  @override
  Future<String?> loadCoachAdvice(
    PredictionRun baseline,
    List<RaceEstimate> estimates,
  ) async {
    capturedBaseline = baseline;
    return 'Steady work!';
  }
}

void main() {
  test('isRunningActivity allows only runs and legacy null types', () {
    expect(LoadRacePredictions.isRunningActivity('run'), isTrue);
    expect(LoadRacePredictions.isRunningActivity(null), isTrue);
    expect(LoadRacePredictions.isRunningActivity('walk'), isFalse);
    expect(LoadRacePredictions.isRunningActivity('hike'), isFalse);
  });

  test('filterRunningActivities excludes walks so they cannot skew baselines', () async {
    final filtered = LoadRacePredictions.filterRunningActivities([
      (distanceMeters: 20000, durationSeconds: 14400, activityType: 'walk'),
      (distanceMeters: 10000, durationSeconds: 3000, activityType: 'run'),
      (distanceMeters: 5000, durationSeconds: 1350, activityType: null),
    ]);

    expect(filtered, hasLength(2));
    final repository = _FakePredictionsRepository(filtered);
    final result = await LoadRacePredictions(repository)();

    expect(result, isNotNull);
    expect(repository.capturedBaseline, (
      distanceMeters: 10000.0,
      durationSeconds: 3000,
    ));
  });
}
