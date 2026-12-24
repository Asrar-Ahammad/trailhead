import '../../run_tracking/data/models/run_isar.dart';
import '../../run_tracking/domain/run_tracking_use_case_calculations.dart';
import 'activity_evidence.dart';
import 'ai_config.dart';
import 'training_insights.dart';

String processingSummary(AiConfig config, String? model, bool saver) =>
    switch (config.mode) {
      AiMode.disabled => 'AI off · tracking available',
      AiMode.cloud =>
        config.isConfigured
            ? 'Cloud · ${config.provider} · ${config.model}'
            : 'Cloud · add a provider key',
      AiMode.local =>
        saver
            ? 'On device · battery saver · statistics only'
            : 'On device · ${model ?? "Essential"}',
    };

String weeklySummary(List<RunIsar> rows, DateTime now) {
  final lines = <String>[];
  for (final type in ['Run', 'Walk']) {
    final report = TrainingReport(rows, now, type, monthly: false);
    final stats = report.current;
    if (stats.rows.isEmpty) continue;
    lines.add(
      '$type · ${stats.distance} · ${(stats.seconds / 60).round()} min\n${report.observation}',
    );
  }
  return lines.isEmpty
      ? 'No completed runs or walks last week.'
      : lines.join('\n\n');
}

/// Rolling 7-day summary ending at [now] so activities completed today appear
/// immediately on the Intelligence overview card.
String recentWeekSummary(List<RunIsar> rows, DateTime now) {
  final cutoff = now.subtract(const Duration(days: 7));
  final limit = now.add(const Duration(minutes: 5));
  final seen = <String>{};
  final lines = <String>[];
  for (final type in ['run', 'walk']) {
    var count = 0;
    var meters = 0.0;
    var seconds = 0;
    for (final run in rows) {
      final start = run.startTime;
      final distance = run.distanceM;
      final duration = run.durationS;
      final statusOk = run.status == 'completed' || run.status == null;
      final kind = (run.activityType ?? 'run') == 'walk' ? 'walk' : 'run';
      if (!statusOk ||
          kind != type ||
          start == null ||
          start.isBefore(cutoff) ||
          start.isAfter(limit) ||
          distance == null ||
          !distance.isFinite ||
          !TrackingCalcs.hasMeasuredDistance(distance) ||
          duration == null ||
          duration <= 0) {
        continue;
      }
      final key = run.clientRunId ?? 'id:${run.id}';
      if (!seen.add(key)) continue;
      count++;
      meters += distance;
      seconds += duration;
    }
    if (count == 0) continue;
    final label = type == 'run' ? 'Run' : 'Walk';
    final km = (meters / 1000).toStringAsFixed(2);
    final duration = ActivityEvidence.clock(seconds);
    final pace = TrackingCalcs.canCalculatePace(meters)
        ? ' · ${ActivityEvidence.clock((seconds * 1000 / meters).round())}/km'
        : '';
    final sessionLabel = count == 1 ? '1 session' : '$count sessions';
    lines.add('$label · $sessionLabel · $km km · $duration$pace');
  }
  return lines.isEmpty
      ? 'No completed runs or walks in the last 7 days.'
      : lines.join('\n');
}
