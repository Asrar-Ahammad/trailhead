import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/navigation/domain/navigation_entity_main_tab.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/async_value.dart'
    as state_async;
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/state_management/global/navigation_cubit_main_tab.dart';
import 'package:trailhead_mobile/shared/widgets/adaptive_columns.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/count_up_text.dart';
import '../../history/presentation/share_activity_screen.dart';
import '../application/run_format_utils.dart';
import '../data/models/run_isar.dart';
import '../domain/run_tracking_use_case_calculations.dart';
import '../domain/run_tracking_use_case_recap_metrics.dart';
import '../state_management/run_tracking_bloc_post_run_summary.dart';
import 'widgets/static_route_map.dart';

/// Signature post-workout completion screen.
///
/// The run is already persisted to Isar when the user stops the activity,
/// so exiting before tapping Save Run preserves the recorded workout.
class PostRunSummaryScreen extends StatefulWidget {
  const PostRunSummaryScreen({
    super.key,
    required this.run,
    required this.points,
  });

  final RunIsar run;
  final List<LatLng> points;

  @override
  State<PostRunSummaryScreen> createState() => _PostRunSummaryScreenState();
}

class _PostRunSummaryScreenState extends State<PostRunSummaryScreen>
    with TickerProviderStateMixin {
  late final PostRunSummaryBloc _summaryBloc;
  StreamSubscription<state_async.AsyncValue<PostRunSummaryData>>?
  _summarySubscription;

  final ScrollController _scrollController = ScrollController();
  late final AnimationController _entranceController;
  late final AnimationController _routeController;
  late final Animation<double> _routeProgress;
  late final Animation<double> _statsMotion;
  late final Animation<double> _secondaryMotion;

  bool _statsAnimationStarted = false;
  bool _prSoundPlayed = false;

  Duration _computeRouteDrawDuration() {
    final distanceKm = (widget.run.distanceM ?? 0.0) / 1000.0;
    final pointCount = widget.points.length;
    final ms = (950 + (distanceKm * 180) + (pointCount * 1.2))
        .round()
        .clamp(950, 3200);
    return Duration(milliseconds: ms);
  }

  @override
  void initState() {
    super.initState();
    final haptics = context.read<HapticsCubit>();
    final audio = context.read<AudioCubit>();
    _summaryBloc = context.read<CreatePostRunSummaryBloc>()(widget.run);
    _summarySubscription = _summaryBloc.stream.listen((state) {
      if (mounted &&
          state.valueOrNull?.isNewPr == true &&
          _entranceController.value >= 0.35 &&
          !_prSoundPlayed) {
        audio.playPrNew();
        haptics.heavyImpact();
        _prSoundPlayed = true;
      }
    });

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    _routeController = AnimationController(
      vsync: this,
      duration: _computeRouteDrawDuration(),
    );

    _routeProgress = CurvedAnimation(
      parent: _routeController,
      curve: Curves.easeInOutCubic,
    );
    _statsMotion = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.15, 0.62, curve: Curves.easeOutCubic),
    );
    _secondaryMotion = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.30, 0.85, curve: Curves.easeOutCubic),
    );

    _entranceController.addListener(() {
      if (_entranceController.value >= 0.15 && !_statsAnimationStarted) {
        setState(() => _statsAnimationStarted = true);
      }
      if (_entranceController.value >= 0.35 && !_prSoundPlayed) {
        if (_summaryBloc.state.valueOrNull?.isNewPr == true) {
          audio.playPrNew();
          haptics.heavyImpact();
          _prSoundPlayed = true;
        }
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _entranceController.value = 1.0;
        _routeController.value = 1.0;
        setState(() => _statsAnimationStarted = true);
      } else {
        _entranceController.forward();
        _routeController.forward();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _entranceController.dispose();
    _routeController.dispose();
    _summarySubscription?.cancel();
    _summaryBloc.close();
    super.dispose();
  }

  void _saveRun() {
    context.read<HapticsCubit>().mediumImpact();
    context.read<NavigationCubit>().selectTab(MainTab.home);
    AppNavigator.popUntil(context, (route) => route.isFirst);
  }

  void _openShare() {
    context.read<HapticsCubit>().lightImpact();
    AppNavigator.push(
      context,
      AppNavigator.materialPageRoute(
        builder: (_) =>
            ShareActivityScreen(run: widget.run, points: widget.points),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final colors = Theme.of(context).extension<AppColors>()!;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final topPad = media.padding.top;
    final bottomPad = media.padding.bottom;
    final baseMapHeight = media.size.height * 0.75;
    final hasMeasuredDistance = TrackingCalcs.hasMeasuredDistance(
      widget.run.distanceM ?? 0,
    );
    final routePoints = hasMeasuredDistance ? widget.points : const <LatLng>[];

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDarkMode ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDarkMode ? Brightness.dark : Brightness.light,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: BlocProvider.value(
        value: _summaryBloc,
        child: BlocBuilder<
          PostRunSummaryBloc,
          state_async.AsyncValue<PostRunSummaryData>
        >(
          bloc: _summaryBloc,
          builder: (context, summaryState) {
            final isNewPr = summaryState.valueOrNull?.isNewPr == true;
            return Scaffold(
              backgroundColor: colors.background,
              body: Stack(
                children: [
                  // 1. Full-bleed 75% parallax hero map + smooth bottom gradient
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _ParallaxHeroMap(
                      scrollController: _scrollController,
                      baseMapHeight: baseMapHeight,
                      topPadding: topPad,
                      points: routePoints,
                      routeProgress: _routeProgress,
                      reduceMotion: reduceMotion,
                      colors: colors,
                    ),
                  ),

                  // 2. Scrollable stats starting cleanly below the 75% map
                  SingleChildScrollView(
                    controller: _scrollController,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      baseMapHeight + AppSpacing.sm,
                      AppSpacing.md,
                      bottomPad + 112,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _EntranceReveal(
                          animation: _statsMotion,
                          reduceMotion: reduceMotion,
                          child: _TelemetrySection(
                            run: widget.run,
                            colors: colors,
                            useMiles: useMiles,
                            animateCountUp:
                                _statsAnimationStarted && !reduceMotion,
                          ),
                        ),
                        if (isNewPr) ...[
                          const SizedBox(height: AppSpacing.md),
                          _EntranceReveal(
                            animation: _secondaryMotion,
                            reduceMotion: reduceMotion,
                            child: _PrBannerCard(colors: colors),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        _EntranceReveal(
                          animation: _secondaryMotion,
                          reduceMotion: reduceMotion,
                          child: _AiCoachCard(
                            colors: colors,
                            summaryState: summaryState,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 3. Top header overlay (Title on left, Time on right)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: _TopOverlayHeader(
                      run: widget.run,
                      topPadding: topPad,
                      colors: colors,
                    ),
                  ),

                  // 4. Frosted floating bottom bar (Share + Save Run)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: _FloatingActionBar(
                      colors: colors,
                      onShare: _openShare,
                      onSave: _saveRun,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ParallaxHeroMap extends StatelessWidget {
  const _ParallaxHeroMap({
    required this.scrollController,
    required this.baseMapHeight,
    required this.topPadding,
    required this.points,
    required this.routeProgress,
    required this.reduceMotion,
    required this.colors,
  });

  final ScrollController scrollController;
  final double baseMapHeight;
  final double topPadding;
  final List<LatLng> points;
  final Animation<double> routeProgress;
  final bool reduceMotion;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final mapPadding = EdgeInsets.fromLTRB(32, topPadding + 72, 32, 108);
    final staticMapLayer = points.isEmpty
        ? Center(
            child: Padding(
              padding: EdgeInsets.only(top: topPadding),
              child: Text(
                'No GPS route recorded',
                style: AppTextStyles.bodyMedium(color: colors.textSecondary),
              ),
            ),
          )
        : SizedBox(
            height: baseMapHeight,
            width: double.infinity,
            child: reduceMotion
                ? StaticRouteMap(
                    points: points,
                    showKilometerMarkers: false,
                    isMonochrome: true,
                    borderRadius: 0,
                    padding: mapPadding,
                  )
                : AnimatedBuilder(
                    animation: routeProgress,
                    builder: (context, _) => StaticRouteMap(
                      points: points,
                      showKilometerMarkers: false,
                      isMonochrome: true,
                      borderRadius: 0,
                      padding: mapPadding,
                      animationProgress: routeProgress.value,
                    ),
                  ),
          );

    final bottomGradient = IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors.background.withValues(alpha: 0.0),
              colors.background.withValues(alpha: 0.72),
              colors.background,
            ],
            stops: const [0.0, 0.62, 1.0],
          ),
        ),
      ),
    );

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: scrollController,
        child: staticMapLayer,
        builder: (context, mapChild) {
          final offset =
              scrollController.hasClients ? scrollController.offset : 0.0;
          final currentHeight = offset < 0
              ? baseMapHeight - offset
              : (baseMapHeight - offset).clamp(0.0, baseMapHeight);
          if (currentHeight <= 0) {
            return Offstage(offstage: true, child: mapChild);
          }

          final parallaxOffset = reduceMotion
              ? 0.0
              : offset.clamp(0.0, baseMapHeight) * 0.35;
          final stretchScale =
              offset < 0 ? (currentHeight / baseMapHeight) : 1.0;

          return SizedBox(
            height: currentHeight,
            width: double.infinity,
            child: DecoratedBox(
              decoration: BoxDecoration(color: colors.surfaceRaised),
              child: ClipRect(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Transform.translate(
                      offset: Offset(0, -parallaxOffset),
                      child: Transform.scale(
                        scale: stretchScale,
                        alignment: Alignment.topCenter,
                        child: mapChild,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 132,
                      child: bottomGradient,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _TopOverlayHeader extends StatelessWidget {
  const _TopOverlayHeader({
    required this.run,
    required this.topPadding,
    required this.colors,
  });

  final RunIsar run;
  final double topPadding;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final title = RunFormatUtils.getRunTitle(
      run.title,
      run.startTime,
      activityType: run.activityType ?? 'run',
      distanceM: run.distanceM,
      subjectiveEffort: run.subjectiveEffort,
      conditions: run.conditions,
    );
    final time = run.startTime?.toLocal();
    final timeLabel = time == null
        ? 'NOW'
        : '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

    return IgnorePointer(
      child: Container(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          topPadding + 12,
          AppSpacing.md,
          28,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              colors.background.withValues(alpha: 0.85),
              colors.background.withValues(alpha: 0.45),
              colors.background.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'RUN COMPLETED',
                    style: AppTextStyles.labelCaps(
                      color: colors.accent,
                    ).copyWith(fontSize: 10),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.title(
                      color: colors.textPrimary,
                    ).copyWith(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colors.surface.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: colors.border),
              ),
              child: Text(
                timeLabel,
                style: AppTextStyles.label(
                  color: colors.textPrimary,
                ).copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EntranceReveal extends StatelessWidget {
  const _EntranceReveal({
    required this.animation,
    required this.reduceMotion,
    required this.child,
  });

  final Animation<double> animation;
  final bool reduceMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion) return child;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = animation.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * 14),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _TelemetrySection extends StatelessWidget {
  const _TelemetrySection({
    required this.run,
    required this.colors,
    required this.useMiles,
    required this.animateCountUp,
  });

  final RunIsar run;
  final AppColors colors;
  final bool useMiles;
  final bool animateCountUp;

  @override
  Widget build(BuildContext context) {
    final distance = run.distanceM ?? 0.0;
    final duration = (run.durationS ?? 0).toDouble();
    final pace = TrackingCalcs.canCalculatePace(distance)
        ? run.avgPaceSPerKm
        : null;
    final metrics = recapMetrics(
      distanceM: distance,
      calories: run.caloriesKcal,
      cadence: run.avgCadenceSpm,
      stride: run.avgStrideLengthM,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Column(
            children: [
              _AnimatedValue(
                target: distance,
                animate: animateCountUp,
                durationMs: 750,
                builder: (val) => Text(
                  RunFormatUtils.formatDistance(val, useMiles),
                  style: AppTextStyles.displayHero(color: colors.textPrimary)
                      .copyWith(
                        fontSize: 84,
                        height: 0.94,
                        letterSpacing: -1.5,
                      ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                useMiles ? 'MILES' : 'KILOMETERS',
                style: AppTextStyles.labelCaps(color: colors.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: colors.border),
          ),
          child: AdaptiveColumns(
            maxColumns: 2,
            minColumnWidth: 110,
            children: [
              _MetricTile(
                label: 'TIME',
                target: duration,
                animate: animateCountUp,
                durationMs: 800,
                formatter: (v) => RunFormatUtils.formatDuration(v.toInt()),
                colors: colors,
              ),
              _MetricTile(
                label: 'AVG PACE /${RunFormatUtils.getUnitStringUpper(useMiles)}',
                target: pace,
                animate: animateCountUp,
                durationMs: 850,
                formatter: (v) =>
                    RunFormatUtils.formatPaceSeconds(v, useMiles: useMiles),
                colors: colors,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: 14,
          ),
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: colors.border),
          ),
          child: AdaptiveColumns(
            maxColumns: 3,
            minColumnWidth: 80,
            children: [
              _MetricTile(
                label: 'CALORIES',
                target: metrics.calories,
                animate: animateCountUp,
                durationMs: 850,
                formatter: (v) => v.toInt().toString(),
                colors: colors,
                compact: true,
              ),
              _MetricTile(
                label: 'CADENCE',
                target: metrics.cadence,
                animate: animateCountUp,
                durationMs: 900,
                formatter: (v) => v.toInt().toString(),
                colors: colors,
                compact: true,
              ),
              _MetricTile(
                label: 'STRIDE (M)',
                target: metrics.stride,
                animate: animateCountUp,
                durationMs: 950,
                formatter: (v) => v.toStringAsFixed(2),
                colors: colors,
                compact: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AnimatedValue extends StatelessWidget {
  const _AnimatedValue({
    required this.target,
    required this.animate,
    required this.durationMs,
    required this.builder,
  });

  final double target;
  final bool animate;
  final int durationMs;
  final Widget Function(double value) builder;

  @override
  Widget build(BuildContext context) {
    if (!animate) return builder(target);
    return CountUpText(
      targetValue: target,
      duration: Duration(milliseconds: durationMs),
      builder: (_, val, _) => builder(val),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.target,
    required this.animate,
    required this.durationMs,
    required this.formatter,
    required this.colors,
    this.compact = false,
  });

  final String label;
  final double? target;
  final bool animate;
  final int durationMs;
  final String Function(double) formatter;
  final AppColors colors;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final style = compact
        ? AppTextStyles.displayMedium(
            color: colors.textPrimary,
          ).copyWith(fontSize: 30)
        : AppTextStyles.displayStat(
            color: colors.textPrimary,
          ).copyWith(fontSize: 40);

    return Column(
      children: [
        if (target == null)
          Text('—', style: style)
        else
          _AnimatedValue(
            target: target!,
            animate: animate,
            durationMs: durationMs,
            builder: (val) => Text(formatter(val), style: style),
          ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTextStyles.labelCaps(
            color: colors.textSecondary,
          ).copyWith(fontSize: compact ? 10 : 11),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _PrBannerCard extends StatelessWidget {
  const _PrBannerCard({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.accent.withValues(alpha: 0.45),
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              PhosphorIcons.trophyFill,
              color: colors.accent,
              size: 22,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'NEW PERSONAL RECORD',
                  style: AppTextStyles.labelCaps(
                    color: colors.accent,
                  ).copyWith(fontSize: 11),
                ),
                const SizedBox(height: 2),
                Text(
                  'You set a new best on this run.',
                  style: AppTextStyles.bodyMedium(color: colors.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AiCoachCard extends StatelessWidget {
  const _AiCoachCard({required this.colors, required this.summaryState});

  final AppColors colors;
  final state_async.AsyncValue<PostRunSummaryData> summaryState;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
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
            child: Icon(
              PhosphorIcons.sparkleFill,
              color: colors.accent,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'COACH RECAP',
                  style: AppTextStyles.labelCaps(
                    color: colors.accent,
                  ).copyWith(fontSize: 11),
                ),
                const SizedBox(height: 6),
                summaryState.when(
                  data: (summaryData) => Text(
                    summaryData.aiSummary,
                    style: AppTextStyles.bodyMedium(
                      color: colors.textPrimary,
                    ).copyWith(height: 1.45),
                  ),
                  loading: () => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          color: colors.accent,
                          backgroundColor: colors.surfaceRaised,
                          minHeight: 4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Analyzing your splits and effort...',
                        style: AppTextStyles.bodyMedium(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  error: (_, _) => Text(
                    'Coach recap unavailable right now.',
                    style: AppTextStyles.bodyMedium(color: colors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingActionBar extends StatelessWidget {
  const _FloatingActionBar({
    required this.colors,
    required this.onShare,
    required this.onSave,
  });

  final AppColors colors;
  final VoidCallback onShare;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            12,
            AppSpacing.md,
            12,
          ),
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.84),
            border: Border(
              top: BorderSide(color: colors.border.withValues(alpha: 0.65)),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                Semantics(
                  button: true,
                  label: 'Share run',
                  child: PressableScale(
                    onTap: onShare,
                    child: Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: colors.surfaceRaised,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.border),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        PhosphorIcons.shareNetworkBold,
                        color: colors.textPrimary,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    button: true,
                    label: 'Save run',
                    child: PressableScale(
                      onTap: onSave,
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: colors.accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              PhosphorIcons.checkBold,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'SAVE RUN',
                              style: AppTextStyles.labelCaps(
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
