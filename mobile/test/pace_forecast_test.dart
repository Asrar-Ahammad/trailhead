import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/pace_forecast.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

void main() {
  List<RunIsar> samples(int n, {bool constant = false}) => [
    for (int i = 0; i < n; i++)
      RunIsar()
        ..activityType = 'run'
        ..startTime = DateTime(2026, 3, 30 - i)
        ..status = 'completed'
        ..durationS = 1500 + (constant ? 0 : i * 12)
        ..distanceM = 5000,
  ];
  test('requires distinct days and improvement over baseline', () {
    expect(PaceForecast.forecast(samples(13)), PaceForecast.insufficient);
    expect(
      PaceForecast.forecast(samples(20, constant: true)),
      PaceForecast.insufficient,
    );
    expect(
      PaceForecast.forecast([...samples(9), ...samples(9)]),
      PaceForecast.insufficient,
    );
    expect(PaceForecast.forecast(samples(20)), contains('12 past predictions'));
  });

  test('evaluate returns typed PaceForecastResult metadata', () {
    final unavailable = PaceForecast.evaluate(samples(5));
    expect(unavailable.isAvailable, isFalse);
    expect(unavailable.reason, PaceForecast.insufficient);
    expect(unavailable.methodVersion, PaceForecast.version);
    expect(unavailable.sampleCount, 5);

    final available = PaceForecast.evaluate(samples(20));
    expect(available.isAvailable, isTrue);
    expect(available.secondsPerKm, isNotNull);
    expect(available.lowSecondsPerKm, isNotNull);
    expect(available.highSecondsPerKm, isNotNull);
    expect(available.highSecondsPerKm!, greaterThan(available.lowSecondsPerKm!));
    expect(available.sampleCount, 20);
    expect(available.validationErrorSeconds, isNotNull);
    expect(available.baselineErrorSeconds, isNotNull);
    expect(
      available.validationErrorSeconds!,
      lessThan(available.baselineErrorSeconds!),
    );
    expect(available.methodVersion, PaceForecast.version);
  });
}
