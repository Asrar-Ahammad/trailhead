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
    Future<Goals> Function()? loadGoals,
    bool Function()? loadAudioCues,
  }) : _saveGoals = saveGoals,
       _saveAudioCues = saveAudioCues,
       _loadGoals = loadGoals,
       _loadAudioCues = loadAudioCues,
       super(const OnboardingSetupState());

  final Future<void> Function(Goals goals) _saveGoals;
  final Future<void> Function(bool enabled) _saveAudioCues;
  final Future<Goals> Function()? _loadGoals;
  final bool Function()? _loadAudioCues;
  bool _hasChanges = false;

  bool get hasChanges => _hasChanges;

  Future<void> loadExistingPreferences() async {
    final audioCues = _loadAudioCues?.call();
    Goals? goals;
    if (_loadGoals != null) {
      try {
        goals = await _loadGoals();
      } catch (_) {
        // Keep defaults if loading existing goals fails.
      }
    }
    if (isClosed || _hasChanges) return;

    final monthlyKm =
        goals != null && goals.monthlyGoalMetric == 'distance'
            ? goals.monthlyGoalTarget.clamp(10, 250).toDouble()
            : state.monthlyTargetKm;
    final dailySteps =
        goals != null && goals.dailyGoalMetric == 'steps'
            ? goals.dailyGoalTarget
            : state.dailyStepsTarget;
    final matchedGoal = OnboardingGoal.values.cast<OnboardingGoal?>().firstWhere(
          (g) => g!.suggestedMonthlyKm == monthlyKm,
          orElse: () => null,
        );

    emit(
      state.copyWith(
        selectedGoal: matchedGoal ?? state.selectedGoal,
        monthlyTargetKm: monthlyKm,
        dailyStepsTarget: dailySteps,
        audioCuesEnabled: audioCues ?? state.audioCuesEnabled,
      ),
    );
  }

  void selectGoal(OnboardingGoal goal) {
    _hasChanges = true;
    emit(
      state.copyWith(
        selectedGoal: goal,
        monthlyTargetKm: goal.suggestedMonthlyKm,
        dailyStepsTarget: goal.suggestedDailySteps,
      ),
    );
  }

  void setMonthlyTargetKm(double km) {
    _hasChanges = true;
    emit(state.copyWith(monthlyTargetKm: km.clamp(10, 250)));
  }

  void setAudioCues(bool enabled) {
    _hasChanges = true;
    emit(state.copyWith(audioCuesEnabled: enabled));
  }

  Future<void> persistPreferences() async {
    Object? firstError;
    StackTrace? firstTrace;
    try {
      await _saveGoals(
        Goals(
          dailyGoalMetric: 'steps',
          dailyGoalTarget: state.dailyStepsTarget,
          monthlyGoalMetric: 'distance',
          monthlyGoalTarget: state.monthlyTargetKm,
        ),
      );
    } catch (error, stackTrace) {
      firstError = error;
      firstTrace = stackTrace;
    }
    try {
      await _saveAudioCues(state.audioCuesEnabled);
    } catch (error, stackTrace) {
      firstError ??= error;
      firstTrace ??= stackTrace;
    }
    if (firstError != null) {
      Error.throwWithStackTrace(firstError, firstTrace!);
    }
  }
}
