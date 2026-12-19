import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/history/presentation/run_detail_screen.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/aurora_background.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/goals_progress_card.dart';
import 'package:trailhead_mobile/features/navigation/domain/navigation_entity_main_tab.dart';
import 'package:trailhead_mobile/features/stats/application/ai_coach_service.dart';
import 'package:trailhead_mobile/features/weather/application/weather_utils.dart';
import 'package:trailhead_mobile/features/weather/presentation/weather_pace_card.dart';
import 'package:trailhead_mobile/features/weather/state_management/weather_bloc_pacing.dart';
import 'package:trailhead_mobile/services/update_service.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/async_value.dart'
    as state_async;
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/state_management/global/navigation_cubit_main_tab.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_spacing.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/retro_loading_indicator.dart';
import 'package:trailhead_mobile/widgets/update_dialog.dart';

import '../../run_tracking/application/run_format_utils.dart';
import '../data/home_repository_implementation_dashboard.dart';
import '../state_management/home_bloc_dashboard.dart';
import 'widgets/home_widget_coach_card.dart';
import 'widgets/home_widget_distance_chart.dart';
import 'widgets/home_widget_fade_in.dart';
import 'widgets/home_widget_tactile_press.dart';
import 'widgets/home_widget_weather_details.dart';
import 'widgets/home_widget_weekly_summary.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => context.read<CreateWeatherBloc>()()),
      BlocProvider(create: (_) => context.read<CreateHomeBloc>()()),
    ],
    child: const _HomeDashboard(),
  );
}

class _HomeDashboard extends StatefulWidget {
  const _HomeDashboard();

  @override
  State<_HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<_HomeDashboard> {
  static bool _hasCheckedUpdate = false;
  late final UpdateService _updateService = UpdateService();

  @override
  void initState() {
    super.initState();
    if (!_hasCheckedUpdate) {
      _hasCheckedUpdate = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkForUpdate());
    }
  }

  Future<void> _checkForUpdate() async {
    final update = await _updateService.checkForUpdate();
    if (!mounted || update == null) return;

    await UpdateDialog.show(
      context,
      info: update,
      updateService: _updateService,
      onLater: () => _updateService.skipVersion(update.version),
    );
  }

  String _getFormattedDate() {
    final now = DateTime.now();
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return '${days[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}';
  }

  @override
  Widget build(BuildContext context) {
    final retroColors = Theme.of(context).extension<AppColors>()!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dashboard = context.watch<HomeBloc>().state;
    final summaryAsync = dashboard.week;
    final aiCoachAsync = dashboard.coach;
    final trendMessageAsync = dashboard.trend;
    final topPadding = MediaQuery.paddingOf(context).top;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: retroColors.background,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: 400,
              child: TickerMode(
                enabled: ModalRoute.isCurrentOf(context) ?? true,
                child: AuroraBackground(
                  color1: retroColors.accent,
                  color2: retroColors.accentMuted,
                ),
              ),
            ),
            SingleChildScrollView(
              padding: EdgeInsets.only(
                left: AppSpacing.lg,
                top: topPadding + 78.0,
                right: AppSpacing.lg,
                bottom: 140.0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  summaryAsync.when(
                    data: (summary) => _buildContent(
                      context,
                      retroColors,
                      summary,
                      aiCoachAsync,
                      trendMessageAsync,
                    ),
                    loading: () => const Padding(
                      padding: EdgeInsets.only(top: 40.0),
                      child: RetroLoadingIndicator(text: 'FETCHING RUNS'),
                    ),
                    error: (err, _) => Padding(
                      padding: const EdgeInsets.only(top: 40.0),
                      child: Center(
                        child: Text(
                          'Could not load dashboard: $err',
                          style: AppTextStyles.bodyMedium(
                            color: retroColors.error,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _buildTopChrome(context, retroColors, topPadding),
          ],
        ),
      ),
    );
  }

  Widget _buildTopChrome(
    BuildContext context,
    AppColors retroColors,
    double topPadding,
  ) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              retroColors.background,
              retroColors.background.withValues(alpha: 0.85),
              retroColors.background.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.72, 1.0],
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          topPadding + 10,
          AppSpacing.lg,
          16,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'TRAILHEAD',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2.2,
                        color: retroColors.textPrimary,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _getFormattedDate(),
                      style: GoogleFonts.pixelifySans(
                        fontSize: 12,
                        letterSpacing: 1.0,
                        color: retroColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _buildWeatherPill(context, retroColors),
          ],
        ),
      ),
    );
  }

  Widget _buildWeatherPill(BuildContext context, AppColors retroColors) {
    return context.watch<WeatherBloc>().state.maybeWhen(
      data: (data) {
        final temp = data.conditions.temperature.round();
        final code = data.conditions.code;
        final isDay = data.conditions.isDay;
        final shortCity = data.conditions.city.split(',').first.trim().toUpperCase();
        final weatherIcon = WeatherUtils.getWeatherIcon(code, isDay: isDay);
        final weatherColor = WeatherUtils.getWeatherColor(
          code,
          retroColors,
          isDay: isDay,
        );

        return ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width * 0.42,
          ),
          child: HomeTactilePress(
            pressedScale: 0.94,
            onTap: () {
              context.read<HapticsCubit>().lightImpact();
              AppNavigator.bottomSheet(
                context,
                (_) => HomeWeatherDetails(colors: retroColors, data: data),
                backgroundColor: retroColors.surface,
                barrierColor: Colors.black.withValues(alpha: 0.35),
                isScrollControlled: true,
                useSafeArea: true,
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: retroColors.surfaceRaised.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: retroColors.border.withValues(alpha: 0.4),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(weatherIcon, color: weatherColor, size: 17),
                  const SizedBox(width: 7),
                  Text(
                    '$temp°',
                    style: GoogleFonts.barlowCondensed(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: retroColors.textPrimary,
                    ),
                  ),
                  if (shortCity.isNotEmpty) ...[
                    const SizedBox(width: 7),
                    Container(
                      width: 3.5,
                      height: 3.5,
                      decoration: BoxDecoration(
                        color: retroColors.textSecondary.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        shortCity,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                          color: retroColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
      loading: () => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: retroColors.surfaceRaised.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(999),
        ),
        child: SizedBox(
          width: 12,
          height: 12,
          child: CircularProgressIndicator(
            strokeWidth: 1.5,
            color: retroColors.accent,
          ),
        ),
      ),
      orElse: () => const SizedBox.shrink(),
    );
  }

  Widget _buildContent(
    BuildContext context,
    AppColors retroColors,
    HomeWeeklyData week,
    state_async.AsyncValue<AiCoachData> aiCoachAsync,
    state_async.AsyncValue<String?> trendMessageAsync,
  ) {
    final summary = week.summary;
    final useMiles = context.watch<DistanceUnitCubit>().state;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        trendMessageAsync.when(
          data: (trend) => trend != null && trend.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: HomeFadeIn(
                    delayMs: 0,
                    child: Text(
                      trend,
                      style: AppTextStyles.bodyLarge(
                        color: retroColors.textSecondary,
                      ),
                    ),
                  ),
                )
              : const SizedBox.shrink(),
          loading: () => const SizedBox.shrink(),
          error: (_, _) => const SizedBox.shrink(),
        ),
        HomeFadeIn(
          delayMs: 40,
          child: HomeWeeklySummary(
            summary: summary,
            colors: retroColors,
            useMiles: useMiles,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        HomeFadeIn(
          delayMs: 90,
          child: HomeTactilePress(
            pressedScale: 0.97,
            onTap: () {
              context.read<HapticsCubit>().mediumImpact();
              context.read<AudioCubit>().playButtonTap();
              context.read<NavigationCubit>().selectTab(MainTab.record);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(
                color: retroColors.accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    PhosphorIcons.playFill,
                    color: retroColors.background,
                    size: 16,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'START RUN / WALK',
                    style: AppTextStyles.title(color: retroColors.background),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        HomeFadeIn(
          delayMs: 140,
          child: aiCoachAsync.when(
            data: (coachData) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: HomeCoachCard(coachData: coachData, colors: retroColors),
            ),
            loading: () => const Padding(
              padding: EdgeInsets.only(bottom: AppSpacing.lg),
              child: RetroLoadingIndicator(text: 'COACH IS ANALYZING'),
            ),
            error: (_, _) => const SizedBox.shrink(),
          ),
        ),
        HomeFadeIn(
          delayMs: 190,
          child: GoalsProgressCard(retroColors: retroColors),
        ),
        const SizedBox(height: AppSpacing.lg),
        HomeFadeIn(
          delayMs: 240,
          child: HomeDistanceChart(
            chartData: summary.chartData,
            colors: retroColors,
            useMiles: useMiles,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        const HomeFadeIn(delayMs: 290, child: WeatherPaceCard()),
        if (week.mostRecentRun != null) ...[
          const SizedBox(height: AppSpacing.xl),
          HomeFadeIn(
            delayMs: 340,
            child: _buildMostRecentRun(
              context,
              retroColors,
              week.mostRecentRun!,
              useMiles,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMostRecentRun(
    BuildContext context,
    AppColors retroColors,
    dynamic run,
    bool useMiles,
  ) {
    final durationMins = ((run.durationS ?? 0) / 60).floor();
    final distanceStr =
        '${RunFormatUtils.formatDistance(run.distanceM ?? 0, useMiles)} ${RunFormatUtils.getUnitString(useMiles)}';
    final subtitle = durationMins > 0
        ? '$distanceStr • $durationMins min'
        : distanceStr;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 10),
          child: Text(
            'LAST ACTIVITY',
            style: GoogleFonts.pixelifySans(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              color: retroColors.accent,
            ),
          ),
        ),
        HomeTactilePress(
          pressedScale: 0.985,
          onTap: () {
            context.read<HapticsCubit>().lightImpact();
            context.read<AudioCubit>().playActivityTap();
            AppNavigator.push(
              context,
              AppNavigator.materialPageRoute(
                builder: (context) => RunDetailScreen(run: run),
              ),
            );
          },
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: retroColors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: retroColors.border.withValues(alpha: 0.55),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: retroColors.accent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    PhosphorIcons.mapTrifoldFill,
                    color: retroColors.accent,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        RunFormatUtils.getRunTitle(
                          run.title,
                          run.startTime,
                          activityType: run.activityType ?? 'run',
                          distanceM: run.distanceM,
                          subjectiveEffort: run.subjectiveEffort,
                          conditions: run.conditions,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyLargeBold(
                          color: retroColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: AppTextStyles.bodyMedium(
                          color: retroColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  PhosphorIcons.caretRight,
                  color: retroColors.textSecondary,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
