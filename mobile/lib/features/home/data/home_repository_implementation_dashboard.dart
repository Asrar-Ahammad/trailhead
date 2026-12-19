import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import '../../history/data/run_history_repository.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../../stats/application/ai_coach_service.dart';
import '../domain/home_use_case_weekly_summary.dart';

typedef HomeWeeklyData = ({WeeklySummary summary, RunIsar? mostRecentRun});

class HomeDashboardRepository {
  HomeDashboardRepository(this.history, this.preferences, this.coach);
  final RunHistoryRepository history;
  final SharedPreferences preferences;
  final AiCoachService coach;

  Stream<HomeWeeklyData> watchWeek() => history.watchDashboardRuns().map(
    (runs) => (
      summary: weeklySummaryForDistances(
        runs.activities,
        now: DateTime.now(),
        restDaysLimit: preferences.getInt('rest_days_limit') ?? 0,
      ),
      mostRecentRun: runs.latest,
    ),
  );

  Future<AiCoachData> loadCoach() => coach.loadCoachData();

  Future<String?> loadTrend() async {
    final cached = preferences.getString('user_performance_summary');
    if (cached == null) return null;
    return (jsonDecode(cached) as Map<String, dynamic>)['trendMessage']
        as String?;
  }
}
