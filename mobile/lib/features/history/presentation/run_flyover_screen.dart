import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_point_isar.dart';
import '../domain/flyover_timeline_model.dart';
import '../state_management/history_bloc_flyover_playback.dart';
import 'widgets/flyover_3d_map_view.dart';
import 'widgets/flyover_actions_pill.dart';
import 'widgets/flyover_circle_button.dart';
import 'widgets/flyover_map_controls.dart';
import 'widgets/flyover_telemetry_hud.dart';
import 'widgets/flyover_scrubber_controls.dart';
import 'widgets/flyover_export_dialog.dart';

/// Full-screen 3D Route Flyover replay screen for completed activities.
class RunFlyoverScreen extends StatefulWidget {
  final RunIsar run;
  final List<RunPointIsar> points;

  const RunFlyoverScreen({
    super.key,
    required this.run,
    required this.points,
  });

  @override
  State<RunFlyoverScreen> createState() => _RunFlyoverScreenState();
}

class _RunFlyoverScreenState extends State<RunFlyoverScreen> {
  late final FlyoverTimeline _timeline;
  late final FlyoverPlaybackBloc _playback;
  final GlobalKey _repaintKey = GlobalKey();
  final GlobalKey<Flyover3DMapViewState> _mapKey = GlobalKey();
  FlyoverMapStyle _mapStyle = FlyoverMapStyle.standard;
  bool _isFollowing = true;

  @override
  void initState() {
    super.initState();
    final useMiles = context.read<DistanceUnitCubit>().state;
    _timeline = FlyoverTimeline.fromRunPoints(
      widget.points,
      useMiles: useMiles,
      fallbackDurationS: widget.run.durationS?.toDouble(),
      fallbackDistanceM: widget.run.distanceM,
      fallbackAvgPaceSPerKm: widget.run.avgPaceSPerKm,
    );
    _playback = FlyoverPlaybackBloc(
      timeline: _timeline,
      playToggleSound: context.read<AudioCubit>().playToggleSwitch,
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Auto-start playback on screen open like Strava Flyover
      _playback.play();
    });
  }

  @override
  void dispose() {
    _playback.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BlocProvider.value(
    value: _playback, child: Builder(builder: _buildFlyover),
  );

  Widget _buildFlyover(BuildContext context) {
    final retroColors = Theme.of(context).extension<AppColors>()!;
    final brightness = Theme.of(context).brightness;
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final playbackState = context.watch<FlyoverPlaybackBloc>().state;
    final controller = _playback;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: brightness == Brightness.dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: brightness,
      ),
      child: Scaffold(
        backgroundColor: retroColors.background,
        body: Stack(
          children: [
            // 1. Video recording target: 3D Map + Floating Telemetry HUD
            Positioned.fill(
              child: RepaintBoundary(
                key: _repaintKey,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: Flyover3DMapView(
                        key: _mapKey,
                        timeline: _timeline,
                        playbackState: playbackState,
                        mapStyle: _mapStyle,
                        onFollowingChanged: (following) {
                          if (_isFollowing != following && mounted) {
                            setState(() => _isFollowing = following);
                          }
                        },
                      ),
                    ),
                    Positioned(
                      top: MediaQuery.of(context).padding.top + 72,
                      left: 16,
                      right: 16,
                      child: FlyoverTelemetryHUD(
                        sample: playbackState.currentSample,
                        useMiles: useMiles,
                        isVisible: playbackState.isTelemetryVisible,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 2. Floating Top Chrome (Excluded from video export)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      retroColors.background.withValues(alpha: 0.72),
                      retroColors.background.withValues(alpha: 0.0),
                    ],
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  16,
                  MediaQuery.of(context).padding.top + 8,
                  16,
                  16,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    FlyoverCircleButton(
                      colors: retroColors,
                      icon: PhosphorIcons.arrowLeft,
                      tooltip: 'Back',
                      onTap: () {
                        context.read<HapticsCubit>().lightImpact();
                        AppNavigator.pop(context);
                      },
                    ),
                    FlyoverActionsPill(
                      colors: retroColors,
                      telemetryVisible: playbackState.isTelemetryVisible,
                      onToggleTelemetry: () {
                        context.read<HapticsCubit>().lightImpact();
                        controller.toggleTelemetry();
                      },
                      onShare: () {
                        context.read<HapticsCubit>().mediumImpact();
                        controller.pause();
                        FlyoverExportDialog.show(
                          context: context,
                          repaintKey: _repaintKey,
                          controller: controller,
                          run: widget.run,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),


          // 3. Map Controls (Excluded from video export)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            right: 16,
            bottom: MediaQuery.of(context).padding.bottom + 196,
            child: FlyoverMapControls(
              selectedStyle: _mapStyle,
              onStyleChanged: (style) => setState(() => _mapStyle = style),
              isFollowing: _isFollowing,
              onRecenter: () => _mapKey.currentState?.reCenter(),
            ),
          ),

          // 4. Bottom Scrubber & Controls Panel (Excluded from video export)
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.of(context).padding.bottom + 8,
            child: FlyoverScrubberControls(
              timeline: _timeline,
              playbackState: playbackState,
              controller: controller,
            ),
          ),
        ],
      ),
    ),
  );
}
}
