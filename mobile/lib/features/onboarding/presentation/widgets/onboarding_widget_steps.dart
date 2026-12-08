import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/onboarding/presentation/widgets/onboarding_widget_kinetic_headline.dart';
import 'package:trailhead_mobile/features/onboarding/presentation/widgets/onboarding_widget_route_canvas.dart';
import 'package:trailhead_mobile/features/onboarding/state_management/onboarding_bloc_setup.dart';
import 'package:trailhead_mobile/features/onboarding/state_management/onboarding_cubit_setup.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';

class _OnboardingStepShell extends StatelessWidget {
  const _OnboardingStepShell({
    required this.colors,
    required this.badge,
    required this.stepIndex,
    required this.totalSteps,
    required this.isActive,
    required this.pageOffset,
    required this.kineticLines,
    required this.subtitle,
    required this.body,
  });

  final AppColors colors;
  final String badge;
  final int stepIndex;
  final int totalSteps;
  final bool isActive;
  final double pageOffset;
  final List<OnboardingKineticLine> kineticLines;
  final String subtitle;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final stepNum = (stepIndex + 1).toString().padLeft(2, '0');
    final totalNum = totalSteps.toString().padLeft(2, '0');

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxHeight < 610;
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: isCompact ? 6 : 12),
                    OnboardingKineticReveal(
                      isActive: isActive,
                      pageOffset: pageOffset,
                      parallaxFactor: 10,
                      offsetY: 10,
                      duration: const Duration(milliseconds: 300),
                      child: SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: colors.accentMuted,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: colors.accent.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                badge,
                                style: AppTextStyles.retroLabel(
                                  color: colors.accent,
                                ),
                              ),
                            ),
                            Text(
                              '$stepNum / $totalNum',
                              style: AppTextStyles.retroLabel(
                                color: colors.textSecondary,
                              ).copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: isCompact ? 12 : 16),
                    OnboardingKineticHeadline(
                      lines: kineticLines,
                      colors: colors,
                      isActive: isActive,
                      pageOffset: pageOffset,
                      fontSize: isCompact ? 38 : 46,
                    ),
                    const SizedBox(height: 10),
                    OnboardingKineticReveal(
                      isActive: isActive,
                      delay: const Duration(milliseconds: 100),
                      duration: const Duration(milliseconds: 360),
                      offsetY: 10,
                      pageOffset: pageOffset,
                      parallaxFactor: 14,
                      child: Text(
                        subtitle,
                        style: AppTextStyles.bodyMedium(
                          color: colors.textSecondary,
                        ).copyWith(height: 1.45),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: isCompact ? 16 : 22),
                OnboardingKineticReveal(
                  isActive: isActive,
                  delay: const Duration(milliseconds: 140),
                  duration: const Duration(milliseconds: 420),
                  offsetY: 16,
                  pageOffset: pageOffset,
                  parallaxFactor: 24,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: body,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Step 1: Welcome Hook (End-State Desire + Animated GPS Route)
// ---------------------------------------------------------------------------
class OnboardingWelcomeStep extends StatelessWidget {
  const OnboardingWelcomeStep({
    super.key,
    required this.colors,
    required this.isActive,
    required this.pageOffset,
    required this.totalSteps,
  });

  final AppColors colors;
  final bool isActive;
  final double pageOffset;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    return _OnboardingStepShell(
      colors: colors,
      badge: 'LOCAL-FIRST RUNNING',
      stepIndex: 0,
      totalSteps: totalSteps,
      isActive: isActive,
      pageOffset: pageOffset,
      kineticLines: const [
        OnboardingKineticLine(text: 'RUN'),
        OnboardingKineticLine(text: 'UNFILTERED.', isAccent: true),
      ],
      subtitle:
          'Every kilometer, split, and shoe mile — calibrated around you and stored 100% on your device.',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OnboardingRouteCanvas(colors: colors, isActive: isActive),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _featurePill(
                colors,
                PhosphorIcons.shieldCheckFill,
                'NO ACCOUNT NEEDED',
              ),
              _featurePill(
                colors,
                PhosphorIcons.speakerHighFill,
                'VOICE PACE CUES',
              ),
              _featurePill(
                colors,
                PhosphorIcons.sneakerFill,
                'SHOE WEAR LAB',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _featurePill(AppColors colors, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: colors.accent),
          const SizedBox(width: 6),
          Text(
            label,
            style: AppTextStyles.labelCaps(
              color: colors.textPrimary,
            ).copyWith(fontSize: 10),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 2: Goal Question (Self-Identification)
// ---------------------------------------------------------------------------
class OnboardingGoalStep extends StatelessWidget {
  const OnboardingGoalStep({
    super.key,
    required this.colors,
    required this.isActive,
    required this.pageOffset,
    required this.totalSteps,
  });

  final AppColors colors;
  final bool isActive;
  final double pageOffset;
  final int totalSteps;

  static IconData _iconFor(OnboardingGoal goal) => switch (goal) {
    OnboardingGoal.habit => PhosphorIcons.flameFill,
    OnboardingGoal.speed => PhosphorIcons.lightningFill,
    OnboardingGoal.endurance => PhosphorIcons.roadHorizonFill,
    OnboardingGoal.longevity => PhosphorIcons.sneakerFill,
  };

  @override
  Widget build(BuildContext context) {
    final selected = context.select(
      (OnboardingSetupCubit c) => c.state.selectedGoal,
    );

    return _OnboardingStepShell(
      colors: colors,
      badge: 'YOUR FOCUS',
      stepIndex: 1,
      totalSteps: totalSteps,
      isActive: isActive,
      pageOffset: pageOffset,
      kineticLines: const [
        OnboardingKineticLine(text: 'WHAT BRINGS YOU'),
        OnboardingKineticLine(text: 'TO THE ROAD?', isAccent: true),
      ],
      subtitle:
          'Pick your main focus so we can tune your starting monthly distance and daily step ring.',
      body: Column(
        children: [
          for (var i = 0; i < OnboardingGoal.values.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _buildGoalOption(
              context: context,
              goal: OnboardingGoal.values[i],
              isSelected: selected == OnboardingGoal.values[i],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGoalOption({
    required BuildContext context,
    required OnboardingGoal goal,
    required bool isSelected,
  }) {
    return PressableScale(
      onTap: () {
        context.read<HapticsCubit>().selectionClick();
        context.read<AudioCubit>().playNavRecord();
        context.read<OnboardingSetupCubit>().selectGoal(goal);
      },
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.accent.withValues(alpha: 0.12)
              : colors.surfaceRaised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? colors.accent : colors.border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isSelected ? colors.accent : colors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected ? colors.accent : colors.border,
                ),
              ),
              child: Icon(
                _iconFor(goal),
                size: 20,
                color: isSelected ? Colors.white : colors.accent,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    goal.title,
                    style: AppTextStyles.bodyLargeBold(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    goal.subtitle,
                    style: AppTextStyles.bodyMedium(
                      color: colors.textSecondary,
                    ).copyWith(fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              isSelected
                  ? PhosphorIcons.checkCircleFill
                  : PhosphorIcons.circle,
              size: 20,
              color: isSelected ? colors.accent : colors.textDisabled,
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 3: Monthly Target + Voice Cues (Functional Personalisation)
// ---------------------------------------------------------------------------
class OnboardingTargetStep extends StatelessWidget {
  const OnboardingTargetStep({
    super.key,
    required this.colors,
    required this.isActive,
    required this.pageOffset,
    required this.totalSteps,
  });

  final AppColors colors;
  final bool isActive;
  final double pageOffset;
  final int totalSteps;

  static const _presets = <double>[30, 60, 80, 120, 160];

  @override
  Widget build(BuildContext context) {
    final setup = context.watch<OnboardingSetupCubit>().state;
    final targetKm = setup.monthlyTargetKm;

    return _OnboardingStepShell(
      colors: colors,
      badge: 'PERSONAL TARGET',
      stepIndex: 2,
      totalSteps: totalSteps,
      isActive: isActive,
      pageOffset: pageOffset,
      kineticLines: const [
        OnboardingKineticLine(text: 'SET YOUR'),
        OnboardingKineticLine(text: 'MONTHLY TARGET', isAccent: true),
      ],
      subtitle:
          'You can change this anytime in Goals. Pick a realistic volume that keeps you showing up.',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: colors.border),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      targetKm.round().toString(),
                      style: AppTextStyles.displayLarge(
                        color: colors.accent,
                      ).copyWith(
                        fontSize: 64,
                        height: 1.0,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'KM / MONTH',
                      style: AppTextStyles.labelCaps(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '≈ ${(targetKm / 4.3).toStringAsFixed(1)} km per week',
                  style: AppTextStyles.retroLabel(
                    color: colors.textSecondary,
                  ).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(height: 14),
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: colors.accent,
                    inactiveTrackColor: colors.surface,
                    thumbColor: colors.accent,
                    overlayColor: colors.accent.withValues(alpha: 0.16),
                  ),
                  child: Slider(
                    value: targetKm,
                    min: 10,
                    max: 250,
                    divisions: 48,
                    onChanged: (value) {
                      context.read<OnboardingSetupCubit>().setMonthlyTargetKm(
                        value.roundToDouble(),
                      );
                    },
                    onChangeEnd: (_) {
                      context.read<HapticsCubit>().selectionClick();
                    },
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final preset in _presets)
                      PressableScale(
                        onTap: () {
                          context.read<HapticsCubit>().selectionClick();
                          context
                              .read<OnboardingSetupCubit>()
                              .setMonthlyTargetKm(preset);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: targetKm.round() == preset.round()
                                ? colors.accent
                                : colors.surface,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: targetKm.round() == preset.round()
                                  ? colors.accent
                                  : colors.border,
                            ),
                          ),
                          child: Text(
                            '${preset.round()} KM',
                            style: AppTextStyles.labelCaps(
                              color: targetKm.round() == preset.round()
                                  ? Colors.white
                                  : colors.textSecondary,
                            ).copyWith(fontSize: 11),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Voice Pace Cues toggle (plays AudioCubit.playToggleSwitch per AGENTS.md)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: colors.surfaceRaised,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Row(
              children: [
                Icon(
                  PhosphorIcons.speakerHighFill,
                  color: colors.accent,
                  size: 20,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Live Voice Pace Cues',
                        style: AppTextStyles.bodyMediumBold(
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        'Hear splits every kilometer',
                        style: AppTextStyles.label(
                          color: colors.textSecondary,
                        ).copyWith(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: setup.audioCuesEnabled,
                  activeThumbColor: colors.accent,
                  onChanged: (enabled) {
                    context.read<AudioCubit>().playToggleSwitch();
                    context.read<HapticsCubit>().selectionClick();
                    context.read<OnboardingSetupCubit>().setAudioCues(enabled);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 4: Personalised Roadmap Bridge (Earned Summary)
// ---------------------------------------------------------------------------
class OnboardingRoadmapStep extends StatelessWidget {
  const OnboardingRoadmapStep({
    super.key,
    required this.colors,
    required this.isActive,
    required this.pageOffset,
    required this.totalSteps,
  });

  final AppColors colors;
  final bool isActive;
  final double pageOffset;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final setup = context.watch<OnboardingSetupCubit>().state;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return _OnboardingStepShell(
      colors: colors,
      badge: 'CALIBRATED PLAN',
      stepIndex: 3,
      totalSteps: totalSteps,
      isActive: isActive,
      pageOffset: pageOffset,
      kineticLines: const [
        OnboardingKineticLine(text: 'BUILT FOR'),
        OnboardingKineticLine(text: 'YOUR STRIDE', isAccent: true),
      ],
      subtitle:
          'Your Home dashboard, daily step ring, and audio coach are pre-configured from your choices.',
      body: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  setup.selectedGoal.summaryTag,
                  style: AppTextStyles.labelCaps(color: colors.accent),
                ),
                Icon(
                  PhosphorIcons.checkCircleFill,
                  color: colors.success,
                  size: 18,
                ),
              ],
            ),
            const SizedBox(height: 12),
            TweenAnimationBuilder<double>(
              tween: Tween<double>(
                begin: reduceMotion ? 1.0 : 0.0,
                end: isActive ? 1.0 : 0.0,
              ),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              builder: (context, progress, _) => ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: colors.surface,
                  valueColor: AlwaysStoppedAnimation(colors.success),
                ),
              ),
            ),
            const SizedBox(height: 18),
            _summaryRow(
              colors,
              PhosphorIcons.targetFill,
              'Monthly Distance',
              '${setup.monthlyTargetKm.round()} km',
            ),
            const SizedBox(height: 12),
            _summaryRow(
              colors,
              PhosphorIcons.footprintsFill,
              'Daily Step Ring',
              '${setup.dailyStepsTarget.round()} steps',
            ),
            const SizedBox(height: 12),
            _summaryRow(
              colors,
              PhosphorIcons.speakerHighFill,
              'Voice Pace Cues',
              setup.audioCuesEnabled ? 'On (every 1 km)' : 'Silent Mode',
            ),
            const SizedBox(height: 12),
            _summaryRow(
              colors,
              PhosphorIcons.lockKeyFill,
              'Data Storage',
              '100% On-Device',
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(
    AppColors colors,
    IconData icon,
    String label,
    String value,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.bodyMedium(color: colors.textSecondary),
            ),
          ),
          Text(
            value,
            style: AppTextStyles.bodyMediumBold(color: colors.textPrimary)
                .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 5: Value-First Permission Priming
// ---------------------------------------------------------------------------
class OnboardingPermissionsStep extends StatelessWidget {
  const OnboardingPermissionsStep({
    super.key,
    required this.colors,
    required this.isActive,
    required this.pageOffset,
    required this.totalSteps,
    required this.status,
    required this.onRequest,
    required this.onRequestBackground,
  });

  final AppColors colors;
  final bool isActive;
  final double pageOffset;
  final int totalSteps;
  final OnboardingStatus status;
  final VoidCallback onRequest;
  final VoidCallback onRequestBackground;

  @override
  Widget build(BuildContext context) {
    final requestingBackground = status == OnboardingStatus.requestingBackground;
    final requiresBackground =
        status == OnboardingStatus.backgroundRequired || requestingBackground;
    final isGranted = requiresBackground ||
        status == OnboardingStatus.alreadyGranted ||
        status == OnboardingStatus.granted;
    final requesting = status == OnboardingStatus.requesting ||
        status == OnboardingStatus.checkingPermissions;
    return _OnboardingStepShell(
      colors: colors,
      badge: 'QUICK SETUP',
      stepIndex: 4,
      totalSteps: totalSteps,
      isActive: isActive,
      pageOffset: pageOffset,
      kineticLines: const [
        OnboardingKineticLine(text: 'NEVER LOSE'),
        OnboardingKineticLine(text: 'A KILOMETER', isAccent: true),
      ],
      subtitle: requiresBackground
          ? 'Choose “Allow all the time” in Android’s location settings to keep recording with your screen locked.'
          : 'Grant location and motion once so routes, pace splits, and step rings record automatically.',
      body: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _permTile(
              colors,
              PhosphorIcons.navigationArrowFill,
              'Route & Live Pace',
              'Records your GPS path even with your screen locked',
            ),
            const SizedBox(height: 12),
            _permTile(
              colors,
              PhosphorIcons.footprintsFill,
              'Cadence & Daily Steps',
              'Powers your stride cadence and daily step ring',
            ),
            const SizedBox(height: 12),
            _permTile(
              colors,
              PhosphorIcons.shieldCheckFill,
              'Private by Design',
              'Runs stay on your device unless you enable AI coaching',
            ),
            const SizedBox(height: 18),
            PressableScale(
              onTap: requesting || isGranted ? null : onRequest,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                decoration: BoxDecoration(
                  color: isGranted
                      ? colors.success.withValues(alpha: 0.15)
                      : colors.accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isGranted ? colors.success : colors.accent,
                  ),
                ),
                alignment: Alignment.center,
                child: requesting
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: colors.accent,
                        ),
                      )
                    : Text(
                        switch ((requiresBackground, isGranted)) {
                          (true, _) => '✓ LOCATION & MOTION READY',
                          (false, true) => '✓ TRACKING PERMISSIONS READY',
                          _ => 'ALLOW LOCATION & MOTION',
                        },
                        textAlign: TextAlign.center,
                        style: AppTextStyles.labelCaps(
                          color: isGranted ? colors.success : colors.accent,
                        ).copyWith(fontSize: 12, letterSpacing: 0.8),
                      ),
              ),
            ),
            if (requiresBackground) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: requestingBackground ? null : onRequestBackground,
                style: TextButton.styleFrom(
                  foregroundColor: colors.accent,
                  minimumSize: const Size(0, 48),
                  textStyle: AppTextStyles.labelCaps(),
                ),
                child: Text(
                  requestingBackground
                      ? 'CHECKING BACKGROUND LOCATION'
                      : 'ALLOW BACKGROUND LOCATION',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _permTile(
    AppColors colors,
    IconData icon,
    String title,
    String subtitle,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: colors.surface,
            shape: BoxShape.circle,
            border: Border.all(color: colors.border),
          ),
          child: Icon(icon, size: 16, color: colors.accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextStyles.bodyMediumBold(color: colors.textPrimary),
              ),
              Text(
                subtitle,
                style: AppTextStyles.label(
                  color: colors.textSecondary,
                ).copyWith(fontSize: 11),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
