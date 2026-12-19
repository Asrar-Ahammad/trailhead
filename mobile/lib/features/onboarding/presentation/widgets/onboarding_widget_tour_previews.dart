import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';

// ---------------------------------------------------------------------------
// Preview 1: Live Tracking Card
// ---------------------------------------------------------------------------
Widget onboardingTrackingPreview(AppColors colors, {bool isActive = true}) {
  return _OnboardingTrackingPreviewCard(colors: colors, isActive: isActive);
}

class _OnboardingTrackingPreviewCard extends StatelessWidget {
  const _OnboardingTrackingPreviewCard({
    required this.colors,
    required this.isActive,
  });

  final AppColors colors;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final targetDistance = isActive ? 5.24 : 0.0;

    return _PreviewCardShell(
      colors: colors,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PulseDot(color: colors.success, animate: isActive),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      'GPS LOCKED',
                      style: AppTextStyles.labelCaps(color: colors.success),
                    ),
                  ),
                ],
              ),
              Icon(PhosphorIcons.personSimpleRun, color: colors.accent, size: 20),
            ],
          ),
          const SizedBox(height: 16),
          // Hero Distance with tabular count-up
          Center(
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween<double>(
                    begin: reduceMotion ? targetDistance : 0.0,
                    end: targetDistance,
                  ),
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 650),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return Text(
                      value.toStringAsFixed(2),
                      style: AppTextStyles.displayLarge(
                        color: colors.textPrimary,
                      ).copyWith(
                        fontSize: 64,
                        height: 1.0,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    );
                  },
                ),
                Text(
                  'KILOMETERS',
                  style: AppTextStyles.labelCaps(color: colors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          // Secondary Stats Grid
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: colors.border),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceAround,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                _buildStatItem('PACE', '4\'38"', colors),
                Container(width: 1, height: 28, color: colors.border),
                _buildStatItem('TIME', '24:18', colors),
                Container(width: 1, height: 28, color: colors.border),
                _buildStatItem('CADENCE', '174', colors),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color, required this.animate});

  final Color color;
  final bool animate;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.animate) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant _PulseDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      return Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final alpha = 0.55 + (_controller.value * 0.45);
        return Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: widget.color.withValues(alpha: alpha),
            shape: BoxShape.circle,
          ),
        );
      },
    );
  }
}

Widget _buildStatItem(String label, String value, AppColors colors) {
  return Column(
    children: [
      Text(
        value,
        style: AppTextStyles.displayMedium(color: colors.accent).copyWith(
          fontSize: 22,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      Text(
        label,
        style: AppTextStyles.label(
          color: colors.textSecondary,
        ).copyWith(fontSize: 10),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Preview 2: Interactive Shoe Rotation Card
// ---------------------------------------------------------------------------
Widget onboardingShoePreview(AppColors colors, {bool isActive = true}) {
  return _OnboardingShoePreviewCard(colors: colors, isActive: isActive);
}

class _OnboardingShoePreviewCard extends StatefulWidget {
  const _OnboardingShoePreviewCard({
    required this.colors,
    required this.isActive,
  });

  final AppColors colors;
  final bool isActive;

  @override
  State<_OnboardingShoePreviewCard> createState() =>
      _OnboardingShoePreviewCardState();
}

class _OnboardingShoePreviewCardState
    extends State<_OnboardingShoePreviewCard> {
  int _selectedShoe = 0;

  static const _shoes = [
    (
      label: 'TEMPO',
      name: 'Endorphin Speed 3',
      role: 'Daily Trainer & Tempos',
      km: 342.0,
      limit: 600.0,
      status: '57% USED',
      isWarning: false,
    ),
    (
      label: 'DAILY',
      name: 'Pegasus 41',
      role: 'Easy & Recovery Miles',
      km: 528.0,
      limit: 600.0,
      status: 'RETIRE SOON',
      isWarning: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shoe = _shoes[_selectedShoe];
    final targetKm = widget.isActive ? shoe.km : 0.0;
    final badgeColor = shoe.isWarning ? colors.warning : colors.success;

    return _PreviewCardShell(
      colors: colors,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Interactive rotation switcher
          Row(
            children: [
              for (var i = 0; i < _shoes.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: PressableScale(
                    onTap: () {
                      if (_selectedShoe == i) return;
                      context.read<HapticsCubit>().selectionClick();
                      setState(() => _selectedShoe = i);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: _selectedShoe == i
                            ? colors.accentMuted
                            : colors.surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _selectedShoe == i
                              ? colors.accent
                              : colors.border,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _shoes[i].label,
                        style: AppTextStyles.labelCaps(
                          color: _selectedShoe == i
                              ? colors.accent
                              : colors.textSecondary,
                        ).copyWith(fontSize: 10),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  PhosphorIcons.sneaker,
                  color: colors.accent,
                  size: 28,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shoe.name,
                      style: AppTextStyles.title(color: colors.textPrimary),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      shoe.role,
                      style: AppTextStyles.bodyMedium(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                shoe.status,
                style: AppTextStyles.labelCaps(
                  color: badgeColor,
                ).copyWith(fontSize: 10),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Kinetic Mileage Count-Up & Progress Bar
          TweenAnimationBuilder<double>(
            tween: Tween<double>(
              begin: reduceMotion ? targetKm : 0.0,
              end: targetKm,
            ),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            builder: (context, km, _) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Text(
                        '${km.round()} km logged',
                        style: AppTextStyles.bodyMediumBold(
                          color: colors.textPrimary,
                        ).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      Text(
                        '${shoe.limit.round()} km limit',
                        style: AppTextStyles.bodyMedium(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (km / shoe.limit).clamp(0.0, 1.0),
                      minHeight: 8,
                      backgroundColor: colors.surface,
                      valueColor: AlwaysStoppedAnimation(
                        shoe.isWarning ? colors.warning : colors.accent,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Preview 3: Interactive Race Predictor
// ---------------------------------------------------------------------------
Widget onboardingPredictionsPreview(AppColors colors, {bool isActive = true}) {
  return _OnboardingPredictionsPreviewCard(colors: colors, isActive: isActive);
}

class _OnboardingPredictionsPreviewCard extends StatefulWidget {
  const _OnboardingPredictionsPreviewCard({
    required this.colors,
    required this.isActive,
  });

  final AppColors colors;
  final bool isActive;

  @override
  State<_OnboardingPredictionsPreviewCard> createState() =>
      _OnboardingPredictionsPreviewCardState();
}

class _OnboardingPredictionsPreviewCardState
    extends State<_OnboardingPredictionsPreviewCard> {
  int _selectedIndex = 0;

  static const _races = [
    (event: '5K ROAD RACE', time: '21:14', pace: '4:15 /km'),
    (event: '10K CLASSIC', time: '44:32', pace: '4:27 /km'),
    (event: 'HALF MARATHON', time: '1:38:47', pace: '4:41 /km'),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors;
    return _PreviewCardShell(
      colors: colors,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              Text(
                'TAP TO INSPECT TARGET',
                style: AppTextStyles.labelCaps(color: colors.accent),
              ),
              Icon(PhosphorIcons.chartLineUpFill, color: colors.accent, size: 18),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < _races.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _buildRaceTile(
              event: _races[i].event,
              time: _races[i].time,
              pace: _races[i].pace,
              colors: colors,
              index: i,
              isActive: widget.isActive,
              isSelected: _selectedIndex == i,
              onTap: () {
                if (_selectedIndex == i) return;
                context.read<HapticsCubit>().selectionClick();
                setState(() => _selectedIndex = i);
              },
            ),
          ],
        ],
      ),
    );
  }
}

Widget _buildRaceTile({
  required String event,
  required String time,
  required String pace,
  required AppColors colors,
  required int index,
  required bool isActive,
  required bool isSelected,
  required VoidCallback onTap,
}) {
  return TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0.0, end: isActive ? 1.0 : 0.0),
    duration: Duration(milliseconds: 340 + (index * 90)),
    curve: Curves.easeOutCubic,
    builder: (context, t, child) {
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      return Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, reduceMotion ? 0 : (1.0 - t) * 10),
          child: child,
        ),
      );
    },
    child: PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? colors.accent.withValues(alpha: 0.12)
              : colors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? colors.accent : colors.border,
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event,
                  style: AppTextStyles.bodyMediumBold(color: colors.textPrimary),
                ),
                Text(
                  pace,
                  style: AppTextStyles.label(
                    color: colors.textSecondary,
                  ).copyWith(fontSize: 11),
                ),
              ],
            ),
            Text(
              time,
              style: AppTextStyles.displayMedium(
                color: isSelected ? colors.accent : colors.textPrimary,
              ).copyWith(
                fontSize: 24,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Preview 4: Value-First Permission Priming Card
// ---------------------------------------------------------------------------
Widget onboardingPermissionsPreview(
  AppColors colors, {
  required bool requesting,
  required bool isGranted,
  required VoidCallback onRequest,
}) {
  return _PreviewCardShell(
    colors: colors,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              isGranted
                  ? PhosphorIcons.checkCircleFill
                  : PhosphorIcons.shieldCheckFill,
              color: isGranted ? colors.success : colors.accent,
              size: 24,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                isGranted ? 'READY TO RECORD' : 'PRIVATE BY DESIGN',
                style: AppTextStyles.labelCaps(
                  color: isGranted ? colors.success : colors.accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildPermBullet(
          icon: PhosphorIcons.navigationArrowFill,
          title: 'Accurate Route & Splits',
          desc: 'Record GPS paths even when your screen is off',
          colors: colors,
        ),
        const SizedBox(height: 10),
        _buildPermBullet(
          icon: PhosphorIcons.footprintsFill,
          title: 'Live Cadence Sensing',
          desc: 'Measure steps & stride rhythm without extra gear',
          colors: colors,
        ),
        const SizedBox(height: 16),
        PressableScale(
          onTap: requesting || isGranted ? null : onRequest,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: isGranted
                  ? colors.success.withValues(alpha: 0.15)
                  : colors.accent.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(12),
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
                    isGranted
                        ? '✓ PERMISSIONS GRANTED'
                        : 'ALLOW LOCATION & MOTION',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.labelCaps(
                      color: isGranted ? colors.success : colors.accent,
                    ).copyWith(fontSize: 12, letterSpacing: 0.8),
                  ),
          ),
        ),
      ],
    ),
  );
}

Widget _buildPermBullet({
  required IconData icon,
  required String title,
  required String desc,
  required AppColors colors,
}) {
  return Row(
    children: [
      Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: colors.surface,
          shape: BoxShape.circle,
          border: Border.all(color: colors.border),
        ),
        child: Icon(icon, color: colors.accent, size: 14),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: AppTextStyles.bodyMediumBold(color: colors.textPrimary),
            ),
            Text(
              desc,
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

class _PreviewCardShell extends StatelessWidget {
  const _PreviewCardShell({required this.colors, required this.child});

  final AppColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}
