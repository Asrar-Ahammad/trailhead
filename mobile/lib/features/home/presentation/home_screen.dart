import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import '../../run_tracking/data/models/run_isar.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/history/presentation/run_detail_screen.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/home_widget_header.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/goals_progress_card.dart';
import 'package:trailhead_mobile/features/navigation/domain/navigation_entity_main_tab.dart';
import 'package:trailhead_mobile/features/stats/application/ai_coach_service.dart';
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
import 'package:trailhead_mobile/shared/widgets/dashboard_loading_label.dart';
import 'package:trailhead_mobile/widgets/update_dialog.dart';

import '../../run_tracking/application/run_format_utils.dart';
import '../data/home_repository_implementation_dashboard.dart';
import '../state_management/home_bloc_dashboard.dart';
import 'widgets/home_widget_coach_card.dart';
import 'widgets/home_widget_fade_in.dart';
import 'widgets/home_widget_tactile_press.dart';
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

  @override
  Widget build(BuildContext context) {
    final retroColors = Theme.of(context).extension<AppColors>()!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dashboard = context.watch<HomeBloc>().state;
    final summaryAsync = dashboard.week;
    final aiCoachAsync = dashboard.coach;
    final trendMessageAsync = dashboard.trend;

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
        body: SafeArea(
          bottom: false,
          child: TickerMode(
            enabled: ModalRoute.isCurrentOf(context) ?? true,
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final inset = constraints.maxWidth < 360
                        ? AppSpacing.md
                        : AppSpacing.lg;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        HomeHeader(date: DateTime.now(), inset: inset),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: EdgeInsets.fromLTRB(
                              inset,
                              AppSpacing.sm,
                              inset,
                              // The outer Scaffold already includes the navbar in this inset.
                              MediaQuery.paddingOf(context).bottom +
                                  AppSpacing.md,
                            ),
                            child: summaryAsync.when(
                              data: (summary) => _buildContent(
                                context,
                                retroColors,
                                summary,
                                aiCoachAsync,
                                trendMessageAsync,
                              ),
                              loading: () => const Padding(
                                padding: EdgeInsets.only(top: 40.0),
                                child: DashboardLoadingLabel(
                                  text: 'FETCHING RUNS',
                                ),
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
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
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
        HomeFadeIn(
          delayMs: 0,
          child: HomeWeeklySummary(
            summary: summary,
            trend: trendMessageAsync.when(
              data: (trend) => trend,
              loading: () => null,
              error: (_, _) => null,
            ),
            colors: retroColors,
            useMiles: useMiles,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        HomeFadeIn(
          delayMs: 35,
          child: HomeTactilePress(
            pressedScale: 0.97,
            onTap: () {
              context.read<HapticsCubit>().mediumImpact();
              context.read<AudioCubit>().playButtonTap();
              context.read<NavigationCubit>().selectTab(MainTab.record);
            },
            child: Semantics(
              button: true,
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: retroColors.accent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'START RUN / WALK',
                        style:
                            AppTextStyles.title(
                              color: retroColors.background,
                            ).copyWith(
                              fontStyle: FontStyle.italic,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      PhosphorIcons.playFill,
                      color: retroColors.background,
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        HomeFadeIn(
          delayMs: 70,
          child: GoalsProgressCard(retroColors: retroColors),
        ),
        HomeFadeIn(
          delayMs: 105,
          child: aiCoachAsync.when(
            data: (coachData) => _section(
              retroColors,
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                child: HomeCoachCard(
                  key: ValueKey(coachData.coachingFeedback),
                  coachData: coachData,
                  colors: retroColors,
                ),
              ),
            ),
            loading: () => _section(
              retroColors,
              const DashboardLoadingLabel(text: 'COACH IS ANALYZING'),
            ),
            error: (_, _) => const SizedBox.shrink(),
          ),
        ),
        HomeFadeIn(
          delayMs: 140,
          child: _section(retroColors, const WeatherPaceCard()),
        ),
        if (week.mostRecentRun != null) ...[
          HomeFadeIn(
            delayMs: 175,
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

  Widget _section(AppColors colors, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Divider(height: 40, thickness: 1, color: colors.border),
      child,
    ],
  );

  Widget _buildMostRecentRun(
    BuildContext context,
    AppColors retroColors,
    RunIsar run,
    bool useMiles,
  ) {
    final durationMins = ((run.durationS ?? 0) / 60).floor();
    final distanceStr =
        '${RunFormatUtils.formatDistance(run.distanceM ?? 0, useMiles)} ${RunFormatUtils.getUnitString(useMiles)}';
    final subtitle = [
      if (run.startTime != null)
        DateFormat.yMMMd().format(run.startTime!.toLocal()),
      distanceStr,
      if (durationMins > 0) '$durationMins min',
    ].join(' · ');

    return _section(
      retroColors,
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
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'LAST ACTIVITY',
                    style: AppTextStyles.labelCaps(
                      color: retroColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    RunFormatUtils.getRunTitle(
                      run.title,
                      run.startTime,
                      activityType: run.activityType ?? 'run',
                      distanceM: run.distanceM,
                      subjectiveEffort: run.subjectiveEffort,
                      conditions: run.conditions,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.title(
                      color: retroColors.textPrimary,
                    ).copyWith(fontWeight: FontWeight.w800),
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
            const SizedBox(width: 12),
            Icon(
              PhosphorIcons.caretRight,
              color: retroColors.textPrimary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
