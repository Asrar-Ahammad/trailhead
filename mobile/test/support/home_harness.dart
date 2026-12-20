import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/features/audio/domain/audio_use_case_play_ui_sound.dart';
import 'package:trailhead_mobile/features/goals/state_management/goals_bloc_edit_targets.dart';
import 'package:trailhead_mobile/features/goals/state_management/goals_bloc_progress.dart';
import 'package:trailhead_mobile/features/haptics/domain/haptics_use_case_play_feedback.dart';
import 'package:trailhead_mobile/features/home/data/home_repository_implementation_dashboard.dart';
import 'package:trailhead_mobile/features/home/presentation/home_screen.dart';
import 'package:trailhead_mobile/features/home/state_management/home_bloc_dashboard.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/stats/application/ai_coach_service.dart';
import 'package:trailhead_mobile/features/weather/state_management/weather_bloc_pacing.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/goals_cubit_targets.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/state_management/global/navigation_cubit_main_tab.dart';
import 'package:trailhead_mobile/shared/state_management/global/run_tracking_cubit_live_session.dart'
    show RunTrackerCubit;
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'home_fixtures.dart';

class DashboardFixture extends LayoutHomeRepository {
  int subscriptions = 0;
  int coachLoads = 0;
  final activity = RunIsar()
    ..title = 'Morning run'
    ..startTime = DateTime(2026, 12, 19, 7)
    ..durationS = 2760
    ..distanceM = 8000;
  @override
  Stream<HomeWeeklyData> watchWeek() {
    subscriptions++;
    return Stream.value((
      summary: (
        runCount: 4,
        distanceKm: 24.0,
        chartData: <double>[5, 0, 7, 0, 4, 8, 0],
        streakDays: 2,
        streakAtRisk: false,
      ),
      mostRecentRun: activity,
    ));
  }

  @override
  Future<AiCoachData> loadCoach() async {
    coachLoads++;
    return AiCoachData(
      coachingFeedback:
          'Your longest run this week was today. Keep tomorrow easy.',
    );
  }

  @override
  Future<String?> loadTrend() async => 'Your weekly distance is increasing.';
}

Widget homeHarness(
  LayoutHomeRepository repository, {
  LayoutWeatherRepository? weather,
  bool dark = false,
  bool miles = false,
  double scale = 1,
  bool reduced = false,
  List<NavigatorObserver> observers = const [],
}) {
  final haptics = LayoutHapticsRepository();
  final audio = LayoutAudioRepository();
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    navigatorObservers: observers,
    theme: ThemeData(
      brightness: dark ? Brightness.dark : Brightness.light,
      extensions: [dark ? AppColors.dark : AppColors.light],
    ),
    home: Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          disableAnimations: reduced,
          textScaler: TextScaler.linear(scale),
        ),
        child: MultiBlocProvider(
          providers: [
            BlocProvider(create: (_) => NavigationCubit()),
            BlocProvider(create: (_) => DistanceUnitCubit(useMiles: miles)),
            BlocProvider(create: (_) => GoalsCubit(LayoutGoalsRepository())),
            BlocProvider(
              create: (_) => HapticsCubit(haptics, PlayHapticFeedback(haptics)),
            ),
            BlocProvider(create: (_) => AudioCubit(audio, PlayUiSound(audio))),
            BlocProvider<RunTrackerCubit>(
              create: (_) => LayoutRunTrackerCubit(),
            ),
          ],
          child: MultiRepositoryProvider(
            providers: [
              RepositoryProvider<CreateWeatherBloc>.value(
                value: () => WeatherBloc(weather ?? LayoutWeatherRepository()),
              ),
              RepositoryProvider<CreateHomeBloc>.value(
                value: () => HomeBloc(repository),
              ),
              RepositoryProvider<CreateGoalProgressBloc>.value(
                value: (metrics) =>
                    GoalProgressBloc(LayoutGoalProgress(), metrics),
              ),
              RepositoryProvider<CreateEditGoalsBloc>(
                create: (context) =>
                    () => EditGoalsBloc(context.read<GoalsCubit>().saveGoals),
              ),
            ],
            child: const HomeScreen(),
          ),
        ),
      ),
    ),
  );
}
