import '../../ai/application/voice_coach.dart';
import '../../ai/presentation/journal_screen.dart';
import '../../../core/di/dependency_injection.dart';
import '../../run_tracking/application/run_analysis_service.dart';
import '../../../shared/state_management/global/ai_config_cubit.dart';
import '../../ai/domain/ai_config.dart';
import '../domain/history_use_case_biometrics.dart';
import 'widgets/history_widget_biometrics.dart';
import 'widgets/history_primary_metric.dart';
import 'package:trailhead_mobile/shared/widgets/adaptive_columns.dart';
import 'package:path/path.dart' as paths;
import '../state_management/history_bloc_route_points.dart';
import '../state_management/history_bloc_activity_actions.dart';
import '../../../shared/state_management/async_value.dart';
import '../../../shared/state_management/global/shoes_cubit_inventory.dart';
import '../../shoes/domain/shoes_repository_inventory.dart';
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'widgets/history_widget_shoe_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:latlong2/latlong.dart';
import 'package:intl/intl.dart';

import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import '../../run_tracking/domain/run_tracking_use_case_calculations.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import '../../run_tracking/data/models/run_point_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/presentation/widgets/static_route_map.dart';
import 'package:trailhead_mobile/features/history/presentation/widgets/run_splits_table.dart';
import 'package:trailhead_mobile/features/history/presentation/widgets/run_charts_section.dart';
import 'package:trailhead_mobile/features/history/presentation/widgets/results_section.dart';
import 'package:trailhead_mobile/features/weather/application/weather_utils.dart';
import 'package:share_plus/share_plus.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'share_activity_screen.dart';
import 'run_flyover_screen.dart';

class RunDetailScreen extends StatefulWidget {
  final RunIsar run;

  const RunDetailScreen({super.key, required this.run});

  @override
  State<RunDetailScreen> createState() => _RunDetailScreenState();
}

class _RunDetailScreenState extends State<RunDetailScreen> {
  bool _analyzing=false;
  bool _cancelRequested = false;
  String? _streamingAnalysis;
  bool _startedVoice = false;
  int _voiceAttempt = 0;
  Future<void> _analyze({bool remove=false})async{
    final service=getIt<RunAnalysisService>();
    if(_analyzing)return;
    if(remove){
      final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(
        title:const Text('Delete analysis?'),content:const Text('Your saved activity will stay unchanged.'),
        actions:[TextButton(onPressed:()=>Navigator.pop(c),child:const Text('Cancel')),TextButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Delete'))]));
      if(ok!=true||!mounted)return;
    }
    setState((){
      _analyzing=true;
      _cancelRequested=false;
      _streamingAnalysis=null;
    });
    try{
      if(remove){await service.clear(widget.run);}
      else if(await service.generateAnalysisForRun(
            widget.run,
            manual:true,
            onProgress:(partial){
              if(mounted && _analyzing){
                setState(()=>_streamingAnalysis=partial);
              }
            },
          )==null && mounted && !_cancelRequested){
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Analysis unavailable. Check your activity, model or processing settings.')));
      }
    } catch(_){
      if(mounted && !_cancelRequested){
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not update analysis.')));
      }
    }finally{
      if(mounted){
        setState((){
          _analyzing=false;
          _cancelRequested=false;
          _streamingAnalysis=null;
        });
      }
    }
  }
  late final HistoryRouteBloc _route;
  late final HistoryActionsBloc _actions;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _route = context.read<CreateHistoryRouteBloc>()(widget.run.clientRunId);
    _actions = context.read<CreateHistoryActionsBloc>()(widget.run, _route);
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    if (_startedVoice && getIt.isRegistered<VoiceCoach>()) {
      final voice = getIt<VoiceCoach>();
      if (voice.isSpeaking.value || voice.isPreparing.value) {
        unawaited(voice.stop());
      }
    }
    _scrollController.dispose();
    _actions.close();
    _route.close();
    super.dispose();
  }

  void _onAction(BuildContext context, HistoryActionState state) {
    final messenger = ScaffoldMessenger.of(context);
    if (state.deleted &&
        ModalRoute.of(context)?.isCurrent == true &&
        AppNavigator.canPop(context)) {
      AppNavigator.pop(context, true);
    } else if (state.file case final file?) {
      context.read<HapticsCubit>().mediumImpact();
      context.read<AudioCubit>().playToggleSwitch();
      final folderLabel = Theme.of(context).platform == TargetPlatform.iOS
          ? 'Files > Trailhead/Trailhead_GPX'
          : 'Downloads/Trailhead_GPX';
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Saved GPX to $folderLabel/:\n${paths.basename(file.path)}',
          ),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'SHARE',
            onPressed: () => Share.shareXFiles([XFile(file.path)]),
          ),
        ),
      );
    } else if (state.error case final error?) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
    }
  }

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider.value(value: _route),
      BlocProvider.value(value: _actions),
    ],
    child: BlocListener<HistoryActionsBloc, HistoryActionState>(
      listener: _onAction,
      child: Builder(builder: _buildDetail),
    ),
  );

  Widget _buildDetail(BuildContext context) {
    final retroColors = Theme.of(context).extension<AppColors>()!;
    final run = widget.run;
    final useMiles = context.watch<DistanceUnitCubit>().state;

    final date = run.startTime != null
        ? DateFormat('EEEE, MMM d, yyyy • h:mm a').format(
            run.startTime!.toLocal(),
          )
        : 'Unknown Date';

    final durationMins = ((run.durationS ?? 0) / 60).floor();
    final durationSecs = ((run.durationS ?? 0) % 60).toString().padLeft(2, '0');

    // Unit-aware distance and pace
    final displayDistance = RunFormatUtils.formatDistance(
      run.distanceM ?? 0,
      useMiles,
    );
    final unitStr = RunFormatUtils.getUnitString(useMiles);

    final distance = run.distanceM;
    final hasRouteDistance = distance == null ||
        TrackingCalcs.hasMeasuredDistance(distance);
    final pacePerKm = run.avgPaceSPerKm;
    final hasPace = pacePerKm != null && pacePerKm.isFinite && pacePerKm > 0 &&
        (distance == null || TrackingCalcs.canCalculatePace(distance));
    final paceText = hasPace
        ? RunFormatUtils.formatPaceSeconds(pacePerKm, useMiles: useMiles)
        : '—';

    final rawPointsAsync = context.watch<HistoryRouteBloc>().state;
    final pointsAsync = rawPointsAsync.when<AsyncValue<List<LatLng>>>(
      data: (points) => AsyncValue.data(
        hasRouteDistance ? HistoryRouteBloc.coordinates(points) : const [],
      ),
      loading: () => const AsyncValue.loading(),
      error: (error, trace) => AsyncValue.error(error, trace),
    );
    final busy = context.select((HistoryActionsBloc bloc) => bloc.state.busy);
    final isDeleting = busy == HistoryAction.delete;
    final isExporting = busy == HistoryAction.exportGpx;

    final topPadding = MediaQuery.of(context).padding.top;
    final baseMapHeight = 400.0 + topPadding;
    const minMapHeight = 0.0;
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDarkMode ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDarkMode ? Brightness.dark : Brightness.light,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Stack(
        children: [
          Scaffold(
            backgroundColor: retroColors.background,
            extendBodyBehindAppBar: true,
            body: Stack(
              children: [
                SingleChildScrollView(
                  controller: _scrollController,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(
                    top: baseMapHeight,
                    bottom: 32.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [

                // 2. Header Info: Date, Title & Weather
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        date,
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.3,
                          color: retroColors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (run.weatherTemp != null && run.weatherCode != null)
                      Builder(
                        builder: (context) {
                          final isDay = run.startTime != null
                              ? (run.startTime!.hour >= 6 &&
                                    run.startTime!.hour < 19)
                              : true;
                          final code = run.weatherCode!.toInt();
                          final weatherIcon = WeatherUtils.getWeatherIcon(
                            code,
                            isDay: isDay,
                          );
                          final weatherColor = WeatherUtils.getWeatherColor(
                            code,
                            retroColors,
                            isDay: isDay,
                          );

                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: retroColors.surfaceRaised,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: retroColors.border.withValues(
                                  alpha: 0.4,
                                ),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  weatherIcon,
                                  color: weatherColor,
                                  size: 14,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${run.weatherTemp!.toStringAsFixed(0)}°C',
                                  style: GoogleFonts.barlowCondensed(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: retroColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  RunFormatUtils.getRunTitle(
                    run.title,
                    run.startTime,
                    activityType: run.activityType ?? 'run',
                    distanceM: run.distanceM,
                    subjectiveEffort: run.subjectiveEffort,
                    conditions: run.conditions,
                  ),
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: retroColors.textPrimary,
                  ),
                ),
                if (run.status == 'completed' &&
                    getIt.isRegistered<RunAnalysisService>()) ...[
                  const SizedBox(height: 14),
                  BlocBuilder<AiConfigCubit, AiConfig>(
                    builder: (context, config) {
                      final hasJournal =
                          run.clientRunId != null && run.clientRunId!.isNotEmpty;
                      final canAnalyze = config.mode != AiMode.disabled;
                      final analyzeLabel = _analyzing
                          ? 'Analyzing…'
                          : config.mode == AiMode.cloud
                          ? 'Analyze (${config.provider})'
                          : run.aiAnalysis == null
                          ? 'Analyze'
                          : 'Refresh';
                      return Row(
                        children: [
                          if (hasJournal)
                            Expanded(
                              child: Material(
                                color: retroColors.surface,
                                borderRadius: BorderRadius.circular(16),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () => AppNavigator.push<void>(
                                    context,
                                    AppNavigator.materialPageRoute<void>(
                                      builder: (_) =>
                                          JournalScreen(run.clientRunId!),
                                    ),
                                  ),
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minHeight: 46,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: retroColors.border.withValues(
                                          alpha: 0.6,
                                        ),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          PhosphorIcons.notePencil,
                                          size: 18,
                                          color: retroColors.textPrimary,
                                        ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            'Journal',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.bodyMediumBold(
                                              color: retroColors.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (hasJournal && canAnalyze)
                            const SizedBox(width: 10),
                          if (canAnalyze)
                            Expanded(
                              child: Material(
                                color: retroColors.accent.withValues(
                                  alpha: _analyzing ? 0.08 : 0.14,
                                ),
                                borderRadius: BorderRadius.circular(16),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: _analyzing ? null : () => _analyze(),
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minHeight: 46,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: retroColors.accent.withValues(
                                          alpha: _analyzing ? 0.25 : 0.45,
                                        ),
                                        width: 1,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        if (_analyzing)
                                          SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: retroColors.accent,
                                            ),
                                          )
                                        else
                                          Icon(
                                            PhosphorIcons.sparkleFill,
                                            size: 18,
                                            color: retroColors.accent,
                                          ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            analyzeLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.bodyMediumBold(
                                              color: retroColors.accent,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (_analyzing && config.mode == AiMode.local) ...[
                            const SizedBox(width: 10),
                            Material(
                              color: retroColors.surface,
                              borderRadius: BorderRadius.circular(16),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: () {
                                  _cancelRequested = true;
                                  getIt<RunAnalysisService>()
                                      .library
                                      .engine
                                      .cancel();
                                },
                                child: Container(
                                  constraints: const BoxConstraints(
                                    minHeight: 46,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: retroColors.border.withValues(
                                        alpha: 0.6,
                                      ),
                                      width: 1,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    'Cancel',
                                    style: AppTextStyles.bodyMediumBold(
                                      color: retroColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
                if ((_streamingAnalysis != null &&
                        _streamingAnalysis!.isNotEmpty) ||
                    (run.aiAnalysis != null &&
                        run.aiAnalysis!.isNotEmpty)) ...[
                  const SizedBox(height: 12),
                  Text(
                    'AI // PERFORMANCE ANALYSIS',
                    style: GoogleFonts.pixelifySans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: retroColors.accent,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: retroColors.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: retroColors.border.withValues(alpha: 0.6),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 3,
                          height: 40,
                          decoration: BoxDecoration(
                            color: retroColors.accent,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    PhosphorIcons.sparkleFill,
                                    color: retroColors.accent,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _streamingAnalysis != null
                                          ? 'COACH INTEL · WRITING'
                                          : 'COACH INTEL',
                                      style: AppTextStyles.labelCaps(
                                        color: retroColors.accent,
                                      ).copyWith(fontSize: 11),
                                    ),
                                  ),
                                  if (getIt.isRegistered<VoiceCoach>() &&
                                      !_analyzing)
                                    Builder(
                                      builder: (context) {
                                        final voice = getIt<VoiceCoach>();
                                        return ListenableBuilder(
                                          listenable: Listenable.merge([
                                            voice.isPreparing,
                                            voice.isSpeaking,
                                          ]),
                                          builder: (context, _) {
                                            final preparing =
                                                voice.isPreparing.value;
                                            final speaking =
                                                voice.isSpeaking.value;
                                            if (preparing || speaking) {
                                              return IconButton(
                                                tooltip: 'Stop',
                                                constraints:
                                                    const BoxConstraints(
                                                      minWidth: 44,
                                                      minHeight: 44,
                                                    ),
                                                padding: EdgeInsets.zero,
                                                visualDensity:
                                                    VisualDensity.compact,
                                                icon: preparing
                                                    ? SizedBox(
                                                        width: 18,
                                                        height: 18,
                                                        child: CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: retroColors
                                                              .accent,
                                                        ),
                                                      )
                                                    : Icon(
                                                        Icons.stop_rounded,
                                                        size: 20,
                                                        color:
                                                            retroColors.accent,
                                                      ),
                                                onPressed: () {
                                                  _voiceAttempt++;
                                                  unawaited(voice.stop());
                                                },
                                              );
                                            }
                                            return IconButton(
                                              tooltip: 'Listen',
                                              constraints: const BoxConstraints(
                                                minWidth: 44,
                                                minHeight: 44,
                                              ),
                                              padding: EdgeInsets.zero,
                                              visualDensity:
                                                  VisualDensity.compact,
                                              icon: Icon(
                                                Icons.volume_up_outlined,
                                                size: 20,
                                                color: retroColors.textPrimary,
                                              ),
                                              onPressed: () async {
                                                final attempt = ++_voiceAttempt;
                                                _startedVoice = true;
                                                bool ok = false;
                                                try {
                                                  final raw =
                                                      run.aiAnalysis ?? '';
                                                  final spokenLines = raw
                                                      .split('\n')
                                                      .map((l) => l.trim())
                                                      .where(
                                                        (l) =>
                                                            l.isNotEmpty &&
                                                            !l.startsWith(
                                                              'On device ·',
                                                            ) &&
                                                            !l.startsWith(
                                                              'Cloud ·',
                                                            ) &&
                                                            !l.startsWith(
                                                              'Statistics ·',
                                                            ),
                                                      )
                                                      .join(' ');
                                                  ok = await voice.speakLong(
                                                    spokenLines.isNotEmpty
                                                        ? spokenLines
                                                        : spokenActivity(run),
                                                  );
                                                } catch (_) {}
                                                if (!ok &&
                                                    mounted &&
                                                    attempt == _voiceAttempt) {
                                                  ScaffoldMessenger.of(
                                                    this.context,
                                                  ).showSnackBar(
                                                    const SnackBar(
                                                      content: Text(
                                                        'Voice unavailable. Check English voices under On device.',
                                                      ),
                                                    ),
                                                  );
                                                }
                                              },
                                            );
                                          },
                                        );
                                      },
                                    ),
                                  IconButton(
                                    tooltip: 'Delete analysis',
                                    constraints: const BoxConstraints(
                                      minWidth: 44,
                                      minHeight: 44,
                                    ),
                                    padding: EdgeInsets.zero,
                                    visualDensity: VisualDensity.compact,
                                    icon: Icon(
                                      Icons.delete_outline,
                                      size: 20,
                                      color: _analyzing
                                          ? retroColors.textDisabled
                                          : retroColors.error,
                                    ),
                                    onPressed: _analyzing
                                        ? null
                                        : () => _analyze(remove: true),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              _CoachAnalysisBody(
                                text: _streamingAnalysis ?? run.aiAnalysis!,
                                colors: retroColors,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),

                // 3. Hero Primary 3-Metric Panel (Distance, Time, Pace)
                Container(
                  decoration: BoxDecoration(
                    color: retroColors.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: retroColors.border.withValues(alpha: 0.6),
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(
                    vertical: 20,
                    horizontal: 16,
                  ),
                  child: AdaptiveColumns(
                    maxColumns: 3,
                    minColumnWidth: 85,
                    children: [
                      HistoryPrimaryMetric(
                        label: 'DISTANCE',
                        value: displayDistance,
                        unit: unitStr.toUpperCase(),
                        highlighted: true,
                      ),
                      HistoryPrimaryMetric(
                        label: 'DURATION',
                        value: '$durationMins:$durationSecs',
                      ),
                      HistoryPrimaryMetric(
                        label: 'AVG PACE',
                        value: paceText,
                        unit: hasPace ? '/${unitStr.toUpperCase()}' : null,
                        highlighted: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // 5. Secondary Biometrics Grid
                Text(
                  'BIOMETRICS & ELEVATION',
                  style: GoogleFonts.pixelifySans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                    color: retroColors.accent,
                  ),
                ),
                const SizedBox(height: 12),

                Builder(
                  builder: (context) {
                    final rawPoints = rawPointsAsync.valueOrNull ?? const <RunPointIsar>[];
                    final route = hasRouteDistance
                        ? rawPoints
                        : const <RunPointIsar>[];
                    final effectiveCadence = _resolveCadence(run, rawPoints);
                    final metrics = activityBiometrics(
                      storedPace: run.avgGapSPerKm,
                      storedElevation: run.elevationGainM,
                      steps: run.stepCount,
                      cadence: effectiveCadence,
                      duration: run.durationS,
                      route: route
                          .map(
                            (point) => (
                              lat: point.lat,
                              lng: point.lng,
                              elevation: point.elevation,
                              timestamp: point.timestamp,
                              isPaused: point.isPaused,
                            ),
                          )
                          .toList(),
                    );
                    final pace = distance == null ||
                            TrackingCalcs.canCalculatePace(distance)
                        ? metrics.pace
                        : null;
                    final elevation = metrics.elevation;
                    return AdaptiveColumns(
                      maxColumns: 3,
                      minColumnWidth: 98,
                      children: [
                        HistoryBiometricTile(
                          retroColors,
                          PhosphorIcons.chartLineUp,
                          'GAP',
                          pace == null
                              ? '—'
                              : '${RunFormatUtils.formatPaceSeconds(pace, useMiles: useMiles)} /$unitStr',
                          tooltipMessage:
                              'Grade-Adjusted Pace estimates your pace on flat terrain.',
                        ),
                        HistoryBiometricTile(
                          retroColors,
                          PhosphorIcons.trendUp,
                          'Elevation gain',
                          elevation == null
                              ? '—'
                              : useMiles
                              ? '${(elevation * 3.28084).round()} ft'
                              : '${elevation.round()} m',
                        ),
                        HistoryBiometricTile(
                          retroColors,
                          PhosphorIcons.flame,
                          'Calories',
                          _metricLabel(
                            hasRouteDistance ? run.caloriesKcal : null,
                            0,
                            'kcal',
                          ),
                        ),
                        HistoryBiometricTile(
                          retroColors,
                          PhosphorIcons.footprints,
                          'Cadence',
                          _metricLabel(effectiveCadence, 0, 'spm'),
                        ),
                        HistoryBiometricTile(
                          retroColors,
                          PhosphorIcons.arrowsOutLineHorizontal,
                          'Stride',
                          _metricLabel(
                            hasRouteDistance ? run.avgStrideLengthM : null,
                            2,
                            'm',
                          ),
                        ),
                        HistoryBiometricTile(
                          retroColors,
                          PhosphorIcons.personSimpleWalk,
                          'Total Steps',
                          metrics.steps?.toString() ?? '—',
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 24),

                // 5. Gear Worn Card (if tracked)
                if (run.clientShoeId != null)
                  context.watch<ShoesCubit>().state.when(
                    data: (inventory) {
                      final shoe = findTrackedShoe(
                        inventory,
                        run.clientShoeId!,
                      );
                      if (shoe == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 28),
                        child: HistoryActivityShoeCard(
                          shoe: shoe,
                          colors: retroColors,
                        ),
                      );
                    },
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                  ),

                // 6. Splits Table
                rawPointsAsync.when(
                  data: (points) => RunSplitsTable(points: points),
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),

                // 7. Results Section (PRs / Records)
                ResultsSection(run: run),

                // 9. AI Summary (Short)
                if (run.aiSummary != null && run.aiSummary!.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: retroColors.surfaceRaised,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: retroColors.border.withValues(alpha: 0.4),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      run.aiSummary!,
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: retroColors.textPrimary,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 28),

                // 10. Interactive Elevation & Pace Charts
                rawPointsAsync.when(
                  data: (points) => hasRouteDistance
                      ? RunChartsSection(run: run, points: points)
                      : const SizedBox.shrink(),
                  loading: () => Center(
                    child: CircularProgressIndicator(color: retroColors.accent),
                  ),
                  error: (_, __) => const SizedBox.shrink(),
                ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _buildParallaxHeroMap(
                  context: context,
                  retroColors: retroColors,
                  run: run,
                  pointsAsync: pointsAsync,
                  rawPointsAsync: rawPointsAsync,
                  useMiles: useMiles,
                  topPadding: topPadding,
                  baseMapHeight: baseMapHeight,
                  minMapHeight: minMapHeight,
                ),
              ),
              Positioned(
                top: topPadding + 8,
                left: 16,
                right: 16,
                child: _buildFloatingTopBar(context, retroColors, run),
              ),
            ],
          ),
        ),
        if (isDeleting || isExporting)
          Container(
            color: retroColors.background.withValues(alpha: 0.7),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: retroColors.accent),
                  if (isExporting) ...[
                    const SizedBox(height: 16),
                    Text(
                      'Exporting GPX...',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: retroColors.textPrimary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    ),
    );
  }

  Widget _buildParallaxHeroMap({
    required BuildContext context,
    required AppColors retroColors,
    required RunIsar run,
    required AsyncValue<List<LatLng>> pointsAsync,
    required AsyncValue<List<RunPointIsar>> rawPointsAsync,
    required bool useMiles,
    required double topPadding,
    required double baseMapHeight,
    required double minMapHeight,
  }) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final staticMapLayer = pointsAsync.when(
      data: (points) => points.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.only(top: topPadding),
                child: Text(
                  'No GPS route recorded',
                  style: AppTextStyles.bodyMedium(
                    color: retroColors.textSecondary,
                  ),
                ),
              ),
            )
          : SizedBox(
              height: baseMapHeight,
              width: double.infinity,
              child: StaticRouteMap(
                points: points,
                interactive: false,
                isMonochrome: true,
                showKilometerMarkers: true,
                useMiles: useMiles,
              ),
            ),
      loading: () => Center(
        child: Padding(
          padding: EdgeInsets.only(top: topPadding),
          child: CircularProgressIndicator(color: retroColors.accent),
        ),
      ),
      error: (_, __) => Center(
        child: Padding(
          padding: EdgeInsets.only(top: topPadding),
          child: Text(
            'Map error',
            style: AppTextStyles.bodyMedium(color: retroColors.error),
          ),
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
              retroColors.background.withValues(alpha: 0.0),
              retroColors.background.withValues(alpha: 0.75),
              retroColors.background,
            ],
            stops: const [0.0, 0.65, 1.0],
          ),
        ),
      ),
    );

    final hasFlyover = (pointsAsync.valueOrNull?.length ?? 0) > 1;

    return AnimatedBuilder(
      animation: _scrollController,
      child: staticMapLayer,
      builder: (context, mapChild) {
        final offset = _scrollController.hasClients
            ? _scrollController.offset
            : 0.0;
        final currentHeight = offset < 0
            ? baseMapHeight - offset
            : (baseMapHeight - offset).clamp(minMapHeight, baseMapHeight);
        if (currentHeight <= 0) {
          return Offstage(offstage: true, child: mapChild);
        }

        final collapseProgress =
            (offset.clamp(0.0, baseMapHeight - minMapHeight) /
                    (baseMapHeight - minMapHeight))
                .clamp(0.0, 1.0);
        final parallaxOffset = reduceMotion
            ? 0.0
            : offset.clamp(0.0, baseMapHeight - minMapHeight) * 0.35;
        final stretchScale =
            offset < 0 ? (currentHeight / baseMapHeight) : 1.0;

        return SizedBox(
          height: currentHeight,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(color: retroColors.surfaceRaised),
            child: ClipRect(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: OverflowBox(
                      minHeight: baseMapHeight,
                      maxHeight: baseMapHeight,
                      alignment: Alignment.topCenter,
                      child: Transform.translate(
                        offset: Offset(0, -parallaxOffset),
                        child: Transform.scale(
                          scale: stretchScale,
                          alignment: Alignment.topCenter,
                          child: mapChild,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 72,
                    child: bottomGradient,
                  ),
                  if (hasFlyover)
                    Positioned(
                      right: 16,
                      bottom: 20,
                      child: IgnorePointer(
                        ignoring: collapseProgress > 0.5,
                        child: Opacity(
                          opacity: (1.0 - collapseProgress * 2).clamp(0.0, 1.0),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () async {
                                final rawPoints =
                                    rawPointsAsync.valueOrNull ?? [];
                                if (context.mounted && rawPoints.isNotEmpty) {
                                  AppNavigator.push(
                                    context,
                                    AppNavigator.materialPageRoute(
                                      builder: (_) => RunFlyoverScreen(
                                        run: run,
                                        points: rawPoints,
                                      ),
                                    ),
                                  );
                                }
                              },
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: retroColors.surface.withValues(
                                    alpha: 0.92,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: retroColors.accent.withValues(
                                      alpha: 0.85,
                                    ),
                                    width: 1.2,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      PhosphorIcons.playFill,
                                      size: 13,
                                      color: retroColors.accent,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '3D FLYOVER',
                                      style: GoogleFonts.spaceGrotesk(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.8,
                                        color: retroColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFloatingTopBar(
    BuildContext context,
    AppColors retroColors,
    RunIsar run,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildCircularBackButton(context, retroColors),
        _buildActionsPill(context, retroColors, run),
      ],
    );
  }

  Widget _buildCircularBackButton(BuildContext context, AppColors retroColors) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: retroColors.surface.withValues(alpha: 0.65),
          shape: CircleBorder(
            side: BorderSide(
              color: retroColors.border.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => AppNavigator.pop(context),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                PhosphorIcons.arrowLeft,
                color: retroColors.textPrimary,
                size: 20,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActionsPill(
    BuildContext context,
    AppColors retroColors,
    RunIsar run,
  ) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: retroColors.surface.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: retroColors.border.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Tooltip(
                message: 'Share activity',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(24),
                    ),
                    onTap: () => _onSharePressed(context, run),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Icon(
                        PhosphorIcons.shareNetwork,
                        color: retroColors.textPrimary,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 20,
                color: retroColors.border.withValues(alpha: 0.35),
              ),
              Tooltip(
                message: 'More options',
                child: Material(
                  color: Colors.transparent,
                  child: Builder(
                    builder: (buttonContext) => InkWell(
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(24),
                      ),
                      onTap: () => _openMoreMenu(
                        buttonContext,
                        context,
                        retroColors,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: Icon(
                          PhosphorIcons.dotsThreeVertical,
                          color: retroColors.textPrimary,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _onSharePressed(BuildContext context, RunIsar run) async {
    if (run.clientRunId == null) return;
    List<LatLng> latLngPoints;
    double? maxElevationM;
    try {
      final routePoints = await _route.load();
      latLngPoints = HistoryRouteBloc.coordinates(routePoints);
      for (final point in routePoints) {
        final ele = point.elevation;
        if (ele != null && (maxElevationM == null || ele > maxElevationM)) {
          maxElevationM = ele;
        }
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not load the activity route.'),
          ),
        );
      }
      return;
    }
    if (context.mounted) {
      AppNavigator.push(
        context,
        AppNavigator.materialPageRoute(
          builder: (_) => ShareActivityScreen(
            run: run,
            points: latLngPoints,
            maxElevationM: maxElevationM,
          ),
        ),
      );
    }
  }

  Future<void> _openMoreMenu(
    BuildContext buttonContext,
    BuildContext screenContext,
    AppColors retroColors,
  ) async {
    final buttonBox = buttonContext.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.maybeOf(buttonContext)?.context.findRenderObject()
            as RenderBox?;
    if (buttonBox == null ||
        overlayBox == null ||
        !buttonBox.attached ||
        !overlayBox.attached ||
        !buttonBox.hasSize ||
        !overlayBox.hasSize) {
      return;
    }

    context.read<HapticsCubit>().lightImpact();
    final topLeft = buttonBox.localToGlobal(
      Offset(0, buttonBox.size.height + 8),
      ancestor: overlayBox,
    );
    final bottomRight = buttonBox.localToGlobal(
      buttonBox.size.bottomRight(const Offset(0, 8)),
      ancestor: overlayBox,
    );
    final position = RelativeRect.fromRect(
      Rect.fromPoints(topLeft, bottomRight),
      Offset.zero & overlayBox.size,
    );

    final selected = await showMenu<String>(
      context: buttonContext,
      position: position,
      color: retroColors.surface,
      elevation: 6,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: retroColors.border.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      items: [
        PopupMenuItem<String>(
          value: 'download_gpx',
          child: Row(
            children: [
              Icon(
                PhosphorIcons.downloadSimple,
                color: retroColors.textPrimary,
                size: 20,
              ),
              const SizedBox(width: 12),
              Text(
                'Download GPX',
                style: AppTextStyles.bodyMedium(color: retroColors.textPrimary),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'delete',
          child: Row(
            children: [
              Icon(
                PhosphorIcons.trash,
                color: retroColors.error,
                size: 20,
              ),
              const SizedBox(width: 12),
              Text(
                'Delete Run',
                style: AppTextStyles.bodyMedium(color: retroColors.error),
              ),
            ],
          ),
        ),
      ],
    );

    if (selected != null && screenContext.mounted) {
      await _onMenuSelected(screenContext, retroColors, selected);
    }
  }

  Future<void> _onMenuSelected(
    BuildContext context,
    AppColors retroColors,
    String value,
  ) async {
    if (value == 'download_gpx') {
      context.read<HapticsCubit>().lightImpact();
      _actions.add(HistoryAction.exportGpx);
    } else if (value == 'delete') {
      final confirm = await AppNavigator.dialog<bool>(
        context,
        (context) => AlertDialog(
          backgroundColor: retroColors.surface,
          title: Text(
            'Delete Workout?',
            style: AppTextStyles.title(color: retroColors.textPrimary),
          ),
          content: Text(
            'This workout data will be permanently removed.',
            style: AppTextStyles.bodyMedium(color: retroColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => AppNavigator.pop(context, false),
              child: Text(
                'Cancel',
                style: AppTextStyles.bodyMediumBold(
                  color: retroColors.textSecondary,
                ),
              ),
            ),
            TextButton(
              onPressed: () => AppNavigator.pop(context, true),
              child: Text(
                'Delete',
                style: AppTextStyles.bodyMediumBold(color: retroColors.error),
              ),
            ),
          ],
        ),
      );

      if (confirm == true && mounted) {
        _actions.add(HistoryAction.delete);
      }
    }
  }
}

double? _resolveCadence(RunIsar run, List<RunPointIsar> points) {
  if (run.avgCadenceSpm != null && run.avgCadenceSpm! > 0) {
    return run.avgCadenceSpm;
  }
  if ((run.stepCount ?? 0) > 0 && (run.durationS ?? 0) > 0) {
    return run.stepCount! * 60.0 / run.durationS!;
  }
  final cadences = points
      .map((p) => p.cadence)
      .whereType<int>()
      .where((c) => c > 0)
      .toList(growable: false);
  if (cadences.isEmpty) return null;
  final total = cadences.reduce((a, b) => a + b);
  return total / cadences.length;
}

String _metricLabel(double? value, int decimals, String unit) =>
    value != null && value > 0
    ? '${value.toStringAsFixed(decimals)} $unit'
    : '—';

class _CoachAnalysisBody extends StatelessWidget {
  const _CoachAnalysisBody({required this.text, required this.colors});

  final String text;
  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    final lines = text
        .split('\n')
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList();
    String? source;
    final body = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (i == 0 &&
          (line.startsWith('On device ·') ||
              line.startsWith('Cloud ·') ||
              line.startsWith('Statistics ·'))) {
        source = line;
      } else {
        body.add(line);
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < body.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _buildLine(body[i]),
        ],
        if (source != null) ...[
          const SizedBox(height: 10),
          Text(
            source,
            style: AppTextStyles.label(
              color: colors.textSecondary,
            ).copyWith(fontSize: 11),
          ),
        ],
      ],
    );
  }

  Widget _buildLine(String line) {
    final match = RegExp(
      r'^(Takeaway|Context|Insight|Next|Next step|What went well|What to watch):\s*(.+)$',
      caseSensitive: false,
    ).firstMatch(line);
    if (match == null) {
      return Text(
        line,
        style: GoogleFonts.spaceGrotesk(
          fontSize: 13.5,
          height: 1.45,
          color: colors.textPrimary,
        ),
      );
    }
    return RichText(
      text: TextSpan(
        style: GoogleFonts.spaceGrotesk(
          fontSize: 13.5,
          height: 1.45,
          color: colors.textPrimary,
        ),
        children: [
          TextSpan(
            text: '${match.group(1)}: ',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: colors.accent,
            ),
          ),
          TextSpan(text: match.group(2)!),
        ],
      ),
    );
  }
}
