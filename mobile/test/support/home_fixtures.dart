import 'package:trailhead_mobile/features/goals/domain/goals_use_case_calculate_progress.dart';
import 'package:trailhead_mobile/shared/state_management/global/run_tracking_cubit_live_session.dart'
    show RunTrackerCubit;
import 'package:trailhead_mobile/features/haptics/domain/haptics_repository_feedback.dart';
import 'package:trailhead_mobile/features/weather/domain/weather_repository_current_conditions.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/features/goals/domain/goals_repository_targets.dart';
import 'package:trailhead_mobile/features/home/data/home_repository_implementation_dashboard.dart';
import 'package:trailhead_mobile/features/stats/application/ai_coach_service.dart';
import 'package:trailhead_mobile/features/run_tracking/state_management/run_tracking_state_live_session.dart';
import 'package:trailhead_mobile/features/audio/domain/audio_repository_ui_sounds.dart';

class LayoutWeatherRepository implements WeatherRepository {
  @override
  Future<WeatherConditions> getCurrentWeather() async =>
      const WeatherConditions(
        temperature: 18,
        windSpeed: 8,
        code: 0,
        isDay: true,
        city: 'Local',
      );
}

class LayoutRunTrackerCubit extends Cubit<RunTrackerState>
    implements RunTrackerCubit {
  LayoutRunTrackerCubit()
    : super(RunTrackerState(status: 'idle', targetPaceSPerKm: 330));

  @override
  void setTargetPace(int? paceS) =>
      emit(RunTrackerState(status: 'idle', targetPaceSPerKm: paceS));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class LayoutHapticsRepository implements HapticsRepository {
  @override
  bool get isEnabled => false;

  @override
  Future<bool> setEnabled(bool enabled) async => true;

  @override
  Future<void> play(HapticEffect effect) async {}
}

class LayoutAudioRepository implements AudioRepository {
  @override
  bool get isEnabled => false;
  @override
  Future<bool> setEnabled(bool enabled) async => true;
  @override
  Future<void> play(AudioCue cue) async {}
}

class LayoutGoalProgress implements GoalProgressRepository {
  @override
  Stream<GoalProgressData> watch(GoalMetrics metrics) =>
      Stream.value((dailyProgress: 2500.0, monthlyProgress: 12.5));
}

class LayoutGoalsRepository implements GoalsRepository {
  Goals stored = const Goals.empty();
  @override
  Future<Goals> load() async => stored;
  @override
  Future<void> save(Goals goals) async {
    stored = goals;
  }
}

class LayoutHomeRepository implements HomeDashboardRepository {
  @override
  Stream<HomeWeeklyData> watchWeek() => const Stream.empty();

  @override
  Future<AiCoachData> loadCoach() async => throw StateError('No coach data');

  @override
  Future<String?> loadTrend() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
