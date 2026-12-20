import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/state_management/global/run_tracking_cubit_live_session.dart';
import '../state_management/weather_bloc_pacing.dart';
import '../application/weather_utils.dart';
import 'package:trailhead_mobile/shared/widgets/dashboard_loading_label.dart';

class WeatherPaceCard extends StatelessWidget {
  const WeatherPaceCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final weatherAsync = context.watch<WeatherBloc>().state;
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final targetPace = context.select(
      (RunTrackerCubit cubit) => cubit.state.targetPaceSPerKm,
    );

    return weatherAsync.when(
      data: (data) {
        final temp = data.conditions.temperature.round();
        final wind = data.conditions.windSpeed.round();
        final adjustmentSeconds = data.adjustmentSeconds;
        final baseAdjustedPaceS = data.adjustedPaceSeconds;
        final weatherCode = data.conditions.code;
        final isDay = data.conditions.isDay;
        final advice = data.advice;
        final paceDigits = data.displayPace(useMiles);
        final String unitLabel = useMiles ? '/ MI' : '/ KM';

        final bool isPaceApplied = targetPace == baseAdjustedPaceS;

        final adjustment = adjustmentSeconds > 0
            ? '+${adjustmentSeconds}s LOAD'
            : adjustmentSeconds < 0
            ? '${adjustmentSeconds}s COOL'
            : 'OPTIMAL';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                Text(
                  'RUN CONDITIONS',
                  style: AppTextStyles.title(
                    color: colors.textPrimary,
                  ).copyWith(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      WeatherUtils.getWeatherIcon(weatherCode, isDay: isDay),
                      size: 18,
                      color: WeatherUtils.getWeatherColor(
                        weatherCode,
                        colors,
                        isDay: isDay,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '$temp°C · $wind km/h wind',
                        style: AppTextStyles.bodyMediumBold(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Weather-adjusted target pace',
              style: AppTextStyles.bodyMedium(color: colors.textSecondary),
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text.rich(
                  TextSpan(
                    text: paceDigits,
                    style: AppTextStyles.displayMedium(
                      color: colors.textPrimary,
                    ),
                    children: [
                      TextSpan(
                        text: ' $unitLabel',
                        style: AppTextStyles.labelCaps(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    context.read<HapticsCubit>().mediumImpact();
                    context.read<RunTrackerCubit>().setTargetPace(
                      isPaceApplied ? null : baseAdjustedPaceS,
                    );
                  },
                  icon: Icon(
                    isPaceApplied
                        ? PhosphorIcons.checkCircleFill
                        : PhosphorIcons.target,
                    color: isPaceApplied ? colors.success : colors.accent,
                    size: 18,
                  ),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      isPaceApplied ? 'Clear pace' : 'Apply pace',
                      maxLines: 1,
                      style: AppTextStyles.bodyMediumBold(
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(
                style: AppTextStyles.bodyMedium(color: colors.textSecondary),
                children: [
                  TextSpan(
                    text: '$adjustment  ',
                    style: AppTextStyles.labelCaps(color: colors.textPrimary),
                  ),
                  TextSpan(text: advice),
                ],
              ),
            ),
          ],
        );
      },
      loading: () => const Center(
        child: DashboardLoadingLabel(text: 'ANALYZING WEATHER PACING'),
      ),
      error: (err, stack) => Row(
        children: [
          Icon(PhosphorIcons.warningCircle, color: colors.warning),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Weather pacing requires location services enabled.',
              style: AppTextStyles.bodyMedium(color: colors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
