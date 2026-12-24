import 'activity_evidence.dart';

String? distanceMilestone(ActivityEvidence data) {
  final before = data.values['prior7dMetres'];
  if (before is! double || !before.isFinite) return null;
  final after = before + (data.values['metres'] as double);
  for (final km in [100, 75, 50, 40, 30, 20, 10, 5]) {
    if (before < km * 1000 && after >= km * 1000) {
      final kind = data.values['type'] == 'walk' ? 'walking' : 'running';
      return 'You reached $km km of $kind over the past seven days. See Training reports for more.';
    }
  }
  return null;
}
