import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:trailhead_mobile/features/weather/application/weather_utils.dart';
import 'package:trailhead_mobile/features/weather/state_management/weather_bloc_pacing.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_spacing.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

import 'home_widget_tactile_press.dart';
import 'home_widget_weather_details.dart';

class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key, required this.date, this.inset = AppSpacing.lg});

  final DateTime date;
  final double inset;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: inset, vertical: 12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Flexible(
              flex: 5,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int i = 0; i < 2; i++)
                          Transform(
                            transform: Matrix4.skewX(-0.4),
                            alignment: Alignment.center,
                            child: Container(
                              width: 5,
                              height: 16,
                              margin: const EdgeInsets.only(right: 3),
                              color: colors.accent,
                            ),
                          ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          'TRAILHEAD',
                          style: AppTextStyles.title(color: colors.textPrimary)
                              .copyWith(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.2,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      DateFormat(
                        'EEEE · d MMM',
                        'en_US',
                      ).format(date).toUpperCase(),
                      style: AppTextStyles.labelCaps(
                        color: colors.textSecondary,
                      ).copyWith(fontSize: 11, letterSpacing: 1),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Align(
                alignment: Alignment.topRight,
                child: _WeatherAction(colors: colors),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeatherAction extends StatelessWidget {
  const _WeatherAction({required this.colors});
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return context.watch<WeatherBloc>().state.maybeWhen(
      data: (data) {
        final conditions = data.conditions;
        final city = conditions.city.split(',').first.trim().toUpperCase();
        final icon = WeatherUtils.getWeatherIcon(
          conditions.code,
          isDay: conditions.isDay,
        );
        final color = WeatherUtils.getWeatherColor(
          conditions.code,
          colors,
          isDay: conditions.isDay,
        );
        return Semantics(
          button: true,
          label: 'Weather details',
          child: HomeTactilePress(
            pressedScale: 0.94,
            onTap: () {
              context.read<HapticsCubit>().lightImpact();
              AppNavigator.bottomSheet(
                context,
                (_) => HomeWeatherDetails(colors: colors, data: data),
                backgroundColor: colors.surface,
                barrierColor: Colors.black.withValues(alpha: 0.35),
                isScrollControlled: true,
                useSafeArea: true,
              );
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: color, size: 20),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          '${conditions.temperature.round()}°',
                          style: AppTextStyles.title(color: colors.textPrimary),
                        ),
                      ],
                    ),
                  ),
                  if (city.isNotEmpty)
                    Text(
                      city,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.labelCaps(
                        color: colors.textSecondary,
                      ).copyWith(fontSize: 10),
                    ),
                ],
              ),
            ),
          ),
        );
      },
      loading: () => Align(
        alignment: Alignment.topRight,
        child: MediaQuery.disableAnimationsOf(context)
            ? Icon(
                Icons.hourglass_empty,
                size: 16,
                color: colors.accent,
                semanticLabel: 'Loading weather',
              )
            : SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(
                  semanticsLabel: 'Loading weather',
                  strokeWidth: 1.5,
                  color: colors.accent,
                ),
              ),
      ),
      orElse: () => const SizedBox.shrink(),
    );
  }
}
