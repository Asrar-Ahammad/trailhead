import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/predictions/domain/predictions_entity_race_predictions.dart';
import 'package:trailhead_mobile/features/predictions/presentation/widgets/predictions_widget_estimate_row.dart';
import 'package:trailhead_mobile/features/predictions/presentation/widgets/predictions_widget_hero_card.dart';
import 'package:trailhead_mobile/features/predictions/state_management/predictions_bloc_race_predictions.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/async_value.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_spacing.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/app_bar_backdrop.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';
import 'package:trailhead_mobile/shared/widgets/retro_loading_indicator.dart';

class PredictionScreen extends StatelessWidget {
  const PredictionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final createBloc = context.read<CreatePredictionsBloc>();

    return BlocProvider(
      create: (_) => createBloc()..add(const PredictionsRequested()),
      child: Scaffold(
        backgroundColor: colors.background,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: Text(
            'RACE PREDICTOR',
            style: AppTextStyles.retroLabelLarge(
              color: colors.textPrimary,
            ).copyWith(fontSize: 20),
          ),
          backgroundColor: colors.surface.withValues(alpha: 0.72),
          elevation: 0,
          flexibleSpace: const AppBarBackdrop(),
          leading: IconButton(
            tooltip: 'Back',
            icon: Icon(PhosphorIcons.caretLeft, color: colors.textPrimary),
            onPressed: () => AppNavigator.pop(context),
          ),
        ),
        body: BlocBuilder<PredictionsBloc, AsyncValue<RacePredictions?>>(
          builder: (context, state) => state.when(
            loading: () => const Center(
              child: RetroLoadingIndicator(text: 'PREDICTING RACE'),
            ),
            data: (predictions) => predictions == null
                ? _buildMessage(
                    context,
                    colors,
                    icon: PhosphorIcons.sneakerMove,
                    title: 'No baseline run yet',
                    message:
                        'Log a run with distance and duration to see your predicted race times and paces.',
                  )
                : _PredictionsContent(predictions: predictions),
            error: (_, _) => _buildMessage(
              context,
              colors,
              icon: PhosphorIcons.warningCircle,
              title: 'Could not load predictions',
              message:
                  'Could not load your recent runs. Try reopening the race predictor.',
              isError: true,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessage(
    BuildContext context,
    AppColors colors, {
    required IconData icon,
    required String title,
    required String message,
    bool isError = false,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: (isError ? colors.error : colors.accent).withValues(
                    alpha: 0.12,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 26,
                  color: isError ? colors.error : colors.accent,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                style: AppTextStyles.title(color: colors.textPrimary),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                message,
                style: AppTextStyles.bodyMedium(
                  color: colors.textSecondary,
                ).copyWith(height: 1.45),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.lg),
              PressableScale(
                onTap: () => AppNavigator.pop(context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceRaised,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.border),
                  ),
                  child: Text(
                    'GO BACK',
                    style: AppTextStyles.labelCaps(color: colors.textPrimary),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PredictionsContent extends StatefulWidget {
  const _PredictionsContent({required this.predictions});

  final RacePredictions predictions;

  @override
  State<_PredictionsContent> createState() => _PredictionsContentState();
}

class _PredictionsContentState extends State<_PredictionsContent> {
  String? _selectedLabel;

  RaceEstimate _resolveSelected(List<RaceEstimate> estimates) {
    if (_selectedLabel != null) {
      for (final estimate in estimates) {
        if (estimate.label == _selectedLabel) return estimate;
      }
    }
    for (final estimate in estimates) {
      if (estimate.label == '5K') return estimate;
    }
    return estimates.first;
  }

  void _selectEstimate(RaceEstimate estimate) {
    if (_selectedLabel == estimate.label) return;
    context.read<HapticsCubit>().selectionClick();
    setState(() => _selectedLabel = estimate.label);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final estimates = widget.predictions.estimates;
    final selected = _resolveSelected(estimates);

    final roadRaces = estimates.where((e) => e.distanceMeters > 400).toList();
    final sprintRaces = estimates.where((e) => e.distanceMeters <= 400).toList();

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        MediaQuery.paddingOf(context).top + AppSpacing.md,
        AppSpacing.md,
        MediaQuery.paddingOf(context).bottom + AppSpacing.xl,
      ),
      children: [
        PredictionsHeroCard(estimate: selected, useMiles: useMiles),
        const SizedBox(height: AppSpacing.md),
        _buildCoachCard(colors, widget.predictions.coachAdvice),
        if (roadRaces.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _buildSectionHeader(
            colors,
            title: 'ROAD & DISTANCE',
            subtitle: 'Tap a distance to inspect',
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final estimate in roadRaces)
            PredictionsEstimateRow(
              estimate: estimate,
              isSelected: estimate.label == selected.label,
              useMiles: useMiles,
              onTap: () => _selectEstimate(estimate),
            ),
        ],
        if (sprintRaces.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.lg),
          _buildSectionHeader(
            colors,
            title: 'TRACK SPRINTS',
            subtitle: 'Approximate only',
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final estimate in sprintRaces)
            PredictionsEstimateRow(
              estimate: estimate,
              isSelected: estimate.label == selected.label,
              useMiles: useMiles,
              onTap: () => _selectEstimate(estimate),
            ),
        ],
        const SizedBox(height: AppSpacing.md),
        _buildMethodologyFooter(colors),
      ],
    );
  }

  Widget _buildCoachCard(AppColors colors, String advice) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(PhosphorIcons.sparkle, color: colors.accent, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'COACH INSIGHT',
                  style: AppTextStyles.labelCaps(
                    color: colors.accent,
                  ).copyWith(fontSize: 11),
                ),
                const SizedBox(height: 4),
                Text(
                  advice,
                  style: AppTextStyles.bodyMedium(
                    color: colors.textPrimary,
                  ).copyWith(height: 1.45),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(
    AppColors colors, {
    required String title,
    required String subtitle,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            title,
            style: AppTextStyles.retroLabel(color: colors.textSecondary),
          ),
          const Spacer(),
          Text(
            subtitle,
            style: AppTextStyles.label(
              color: colors.textSecondary,
            ).copyWith(fontSize: 11, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _buildMethodologyFooter(AppColors colors) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(PhosphorIcons.info, size: 16, color: colors.textSecondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Projections use the Riegel formula from your longest recent valid run. '
              'Short track sprints (100–400 m) depend heavily on anaerobic speed and are less predictable.',
              style: AppTextStyles.bodyMedium(
                color: colors.textSecondary,
              ).copyWith(fontSize: 12, height: 1.45),
            ),
          ),
        ],
      ),
    );
  }
}
