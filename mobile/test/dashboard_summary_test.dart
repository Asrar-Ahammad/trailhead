import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/dashboard_summary.dart';
import 'package:trailhead_mobile/features/ai/domain/ai_config.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

void main() {
  test('summary separates last week and hides unused cloud credentials', () {
    const config = AiConfig(
      provider: 'example',
      model: 'remote',
      apiKey: 'secret',
    );
    expect(
      processingSummary(config, 'Lite', true),
      contains('statistics only'),
    );
    expect(processingSummary(config, 'Lite', false), 'On device · Lite');
    final rows = [
      for (final d in [4, 5])
        RunIsar()
          ..activityType = 'run'
          ..status = 'completed'
          ..startTime = DateTime(2026, 1, d)
          ..durationS = 1200
          ..distanceM = 3000,
    ];
    expect(
      weeklySummary(rows, DateTime(2026, 1, 6)),
      contains('Run · 3.00 km · 20 min'),
    );
  });
}
