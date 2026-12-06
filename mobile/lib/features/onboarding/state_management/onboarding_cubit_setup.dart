import 'package:flutter_bloc/flutter_bloc.dart';
import '../../goals/domain/goals_repository_targets.dart';

typedef CreateOnboardingSetupCubit = OnboardingSetupCubit Function();

enum OnboardingGoal {
  habit(
    title: 'Build a daily habit',
    subtitle: 'Consistent steps, easy runs & momentum',
    suggestedMonthlyKm: 40,
    suggestedDailySteps: 6000,
    summaryTag: 'DAILY CONSISTENCY',
  ),
  speed(
    title: 'Run a faster 5K / 10K',
    subtitle: 'Pace splits, cadence cues & race targets',
    suggestedMonthlyKm: 80,
    suggestedDailySteps: 7500,
    summaryTag: 'SPEED & PACING',
  ),
  endurance(
    title: 'Train for Half / Full',
    subtitle: 'Long-run volume & finish predictions',
    suggestedMonthlyKm: 140,
    suggestedDailySteps: 9000,
    summaryTag: 'ENDURANCE VOLUME',
  ),
  longevity(
    title: 'Protect knees & shoes',
    subtitle: 'Smart shoe rotation & retirement alerts',
    suggestedMonthlyKm: 60,
    suggestedDailySteps: 6500,
    summaryTag: 'GEAR LONGEVITY',
  );

  const OnboardingGoal({
    required this.title,
    required this.subtitle,
    required this.suggestedMonthlyKm,
    required this.suggestedDailySteps,
    required this.summaryTag,
  });

  final String title;
  final String subtitle;
  final double suggestedMonthlyKm;
  final double suggestedDailySteps;
  final String summaryTag;
}

class OnboardingSetupState {
  const OnboardingSetupState({
    this.selectedGoal = OnboardingGoal.speed,
    this.monthlyTargetKm = 80,
    this.dailyStepsTarget = 7500,
    this.audioCuesEnabled = true,
  });

  final OnboardingGoal selectedGoal;
  final double monthlyTargetKm;
  final double dailyStepsTarget;
  final bool audioCuesEnabled;

  OnboardingSetupState copyWith({
    OnboardingGoal? selectedGoal,
    double? monthlyTargetKm,
    double? dailyStepsTarget,
    bool? audioCuesEnabled,
  }) => OnboardingSetupState(
    selectedGoal: selectedGoal ?? this.selectedGoal,
    monthlyTargetKm: monthlyTargetKm ?? this.monthlyTargetKm,
    dailyStepsTarget: dailyStepsTarget ?? this.dailyStepsTarget,
    audioCuesEnabled: audioCuesEnabled ?? this.audioCuesEnabled,
  );
}

class OnboardingSetupCubit extends Cubit<OnboardingSetupState> {
  OnboardingSetupCubit({
    required Future<void> Function(Goals goals) saveGoals,
    required Future<void> Function(bool enabled) saveAudioCues,
  }) : _saveGoals = saveGoals,
       _saveAudioCues = saveAudioCues,
       super(const OnboardingSetupState());

  final Future<void> Function(Goals goals) _saveGoals;
  final Future<void> Function(bool enabled) _saveAudioCues;

  void selectGoal(OnboardingGoal goal) {
    emit(
      state.copyWith(
        selectedGoal: goal,
        monthlyTargetKm: goal.suggestedMonthlyKm,
        dailyStepsTarget: goal.suggestedDailySteps,
      ),
    );
  }

  void setMonthlyTargetKm(double km) {
    emit(state.copyWith(monthlyTargetKm: km.clamp(10, 250)));
  }

  void setAudioCues(bool enabled) {
    emit(state.copyWith(audioCuesEnabled: enabled));
  }

  Future<void> persistPreferences() async {
    await _saveGoals(
      Goals(
        dailyGoalMetric: 'steps',
        dailyGoalTarget: state.dailyStepsTarget,
        monthlyGoalMetric: 'distance',
        monthlyGoalTarget: state.monthlyTargetKm,
      ),
    );
    await _saveAudioCues(state.audioCuesEnabled);
  }
}
