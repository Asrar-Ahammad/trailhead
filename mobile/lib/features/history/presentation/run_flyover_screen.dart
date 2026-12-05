import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'dart:ui';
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
                        timeline: _timeline,
                        playbackState: playbackState,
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
                    _FlyoverCircleButton(
                      colors: retroColors,
                      icon: PhosphorIcons.arrowLeft,
                      tooltip: 'Back',
                      onTap: () {
                        context.read<HapticsCubit>().lightImpact();
                        AppNavigator.pop(context);
                      },
                    ),
                    _FlyoverActionsPill(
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


          // 3. Bottom Scrubber & Controls Panel (Excluded from video export)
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

class _FlyoverCircleButton extends StatefulWidget {
  const _FlyoverCircleButton({
    required this.colors,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final AppColors colors;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  State<_FlyoverCircleButton> createState() => _FlyoverCircleButtonState();
}

class _FlyoverCircleButtonState extends State<_FlyoverCircleButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Tooltip(
      message: widget.tooltip,
      child: GestureDetector(
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: (_pressed && !reduceMotion) ? 0.92 : 1.0,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          child: ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: widget.colors.surface.withValues(alpha: 0.65),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.colors.border.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Icon(
                  widget.icon,
                  color: widget.colors.textPrimary,
                  size: 20,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FlyoverActionsPill extends StatelessWidget {
  const _FlyoverActionsPill({
    required this.colors,
    required this.telemetryVisible,
    required this.onToggleTelemetry,
    required this.onShare,
  });

  final AppColors colors;
  final bool telemetryVisible;
  final VoidCallback onToggleTelemetry;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: colors.surface.withValues(alpha: 0.65),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: colors.border.withValues(alpha: 0.35),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: const BorderRadius.horizontal(
                    left: Radius.circular(999),
                  ),
                  onTap: onToggleTelemetry,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    child: Icon(
                      telemetryVisible
                          ? PhosphorIcons.chartBarFill
                          : PhosphorIcons.chartBar,
                      color: telemetryVisible
                          ? colors.accent
                          : colors.textSecondary,
                      size: 20,
                    ),
                  ),
                ),
              ),
              Container(
                width: 1,
                height: 20,
                color: colors.border.withValues(alpha: 0.35),
              ),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: const BorderRadius.horizontal(
                    right: Radius.circular(999),
                  ),
                  onTap: onShare,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    child: Icon(
                      PhosphorIcons.shareNetwork,
                      color: colors.accent,
                      size: 20,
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
}
