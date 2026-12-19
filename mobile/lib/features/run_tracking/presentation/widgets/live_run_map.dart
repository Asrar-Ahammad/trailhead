import 'dart:math' as math;
import '../../domain/route_point_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:trailhead_mobile/shared/state_management/global/run_tracking_cubit_route_map.dart';
import 'package:trailhead_mobile/shared/state_management/global/run_tracking_cubit_live_session.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../domain/route_polyline_smoother.dart';
import '../../domain/run_tracking_use_case_calculations.dart';
import '../../domain/run_tracking_use_case_heading_fusion.dart';
import '../../state_management/run_tracking_bloc_heading.dart';
import 'location_markers.dart';

/// Live map widget rendered during an active run (foreground only).
///
/// Two visual states:
///   * **Locating** – full-canvas radar sweep while GPS fix is pending.
///   * **Located**  – static two-ring dot on the user's exact position.
class LiveRunMap extends StatefulWidget {
  final LatLng? initialLocation;

  const LiveRunMap({super.key, this.initialLocation});

  @override
  State<LiveRunMap> createState() => _LiveRunMapState();
}

class _LiveRunMapState extends State<LiveRunMap>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  late final HeadingBloc _heading;
  bool? _visible;
  Brightness? _tileBrightness;
  late Widget _tiles;

  static const LatLng _defaultCenter = LatLng(20.0, 0.0);
  static const double _runningZoom = 18.0;
  static const double _defaultZoom = 2.0;
  static const String _osmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// Last position the camera was centered on.
  /// Used to detect when position changes so we can re-center.
  LatLng? _lastCenteredAt;
  bool _followLocation = true;

  /// Falls to true after 12 s to guarantee the locating overlay is
  /// always dismissed even when GPS is completely unavailable.
  bool _locationTimedOut = false;
  bool _radarFading = false;

  late final AnimationController _tipController;
  LatLng? _tipFrom;
  LatLng? _tipTo;
  DateTime? _lastFixAt;

  late final Ticker _rotationTicker;
  Duration _lastRotationTick = Duration.zero;
  double _currentMapRotation = 0.0;
  double _targetMapRotation = 0.0;
  bool _isActivityActive = false;

  int _cachedPointCount = -1;
  LatLng? _cachedLastPoint;
  final List<LatLng> _cleanRawPoints = [];
  List<LatLng> _settledSmooth = [];
  int _settledSpanCount = 0; // number of committed spans (0.._settledSpanCount)
  List<LatLng> _cachedPrefixSmooth = const [];
  List<LatLng> _cachedFullSmooth = const [];

  LatLng? get _currentTip {
    final to = _tipTo;
    if (to == null) return null;
    final from = _tipFrom;
    if (from == null || _tipController.value >= 1.0) return to;
    final t = _tipController.value;
    return LatLng(
      from.latitude + (to.latitude - from.latitude) * t,
      from.longitude + (to.longitude - from.longitude) * t,
    );
  }

  void _updateCachedRoute(List<LatLng> points) {
    final last = points.isEmpty ? null : points.last;
    if (_cachedPointCount == points.length && _cachedLastPoint == last) return;

    final isIncrementalAppend =
        _cachedPointCount >= 0 && points.length > _cachedPointCount;
    if (!isIncrementalAppend) {
      _cleanRawPoints.clear();
      _settledSmooth = [];
      _settledSpanCount = 0;
    }

    final startIdx = isIncrementalAppend ? _cachedPointCount : 0;
    for (var i = startIdx; i < points.length; i++) {
      final curr = points[i];
      if (_cleanRawPoints.isEmpty) {
        _cleanRawPoints.add(curr);
      } else {
        final prev = _cleanRawPoints.last;
        final dLat = curr.latitude - prev.latitude;
        final dLng = curr.longitude - prev.longitude;
        if (dLat * dLat + dLng * dLng > 1e-12) {
          _cleanRawPoints.add(curr);
        }
      }
    }

    _cachedPointCount = points.length;
    _cachedLastPoint = last;

    final n = _cleanRawPoints.length;
    if (n < 3) {
      _cachedFullSmooth = List<LatLng>.unmodifiable(_cleanRawPoints);
      _cachedPrefixSmooth = n >= 2
          ? List<LatLng>.unmodifiable(_cleanRawPoints.sublist(0, n - 1))
          : const [];
      return;
    }

    if (_settledSmooth.isEmpty) {
      _settledSmooth.add(_cleanRawPoints.first);
    }

    // Commit spans whose 4-point neighborhood (p0, p1, p2, p3) is finalized
    // and won't change even for the prefix (which excludes _cleanRawPoints.last).
    final targetSettledSpans = (n - 3).clamp(0, n - 1);
    while (_settledSpanCount < targetSettledSpans) {
      final i = _settledSpanCount;
      final p0 = i == 0
          ? LatLng(
              2 * _cleanRawPoints[0].latitude - _cleanRawPoints[1].latitude,
              2 * _cleanRawPoints[0].longitude - _cleanRawPoints[1].longitude,
            )
          : _cleanRawPoints[i - 1];
      final p1 = _cleanRawPoints[i];
      final p2 = _cleanRawPoints[i + 1];
      final p3 = _cleanRawPoints[i + 2];
      _settledSmooth.addAll(smoothRouteSpan(p0, p1, p2, p3, segments: 4));
      _settledSpanCount++;
    }

    // Build only the final 1-2 tail spans for prefix and full route in O(1).
    _cachedPrefixSmooth = _buildTailSmooth(endCount: n - 1);
    _cachedFullSmooth = _buildTailSmooth(endCount: n);
  }

  List<LatLng> _buildTailSmooth({required int endCount}) {
    if (endCount < 2) return const [];
    final out = <LatLng>[];
    for (var i = _settledSpanCount; i < endCount - 1; i++) {
      final p0 = i == 0
          ? LatLng(
              2 * _cleanRawPoints[0].latitude - _cleanRawPoints[1].latitude,
              2 * _cleanRawPoints[0].longitude - _cleanRawPoints[1].longitude,
            )
          : _cleanRawPoints[i - 1];
      final p1 = _cleanRawPoints[i];
      final p2 = _cleanRawPoints[i + 1];
      final p3 = i + 2 < endCount
          ? _cleanRawPoints[i + 2]
          : LatLng(
              2 * p2.latitude - p1.latitude,
              2 * p2.longitude - p1.longitude,
            );
      out.addAll(smoothRouteSpan(p0, p1, p2, p3, segments: 4));
    }
    return RoutePointView(_settledSmooth, after: out);
  }

  void _animateToPosition(LatLng? livePosition, {required bool reduceMotion}) {
    if (livePosition == null || livePosition == _tipTo) return;
    final now = DateTime.now();
    final elapsedMs = _lastFixAt == null
        ? 1000
        : now.difference(_lastFixAt!).inMilliseconds.clamp(450, 1600);
    _lastFixAt = now;

    final current = _currentTip;
    _tipFrom = (reduceMotion || current == null) ? livePosition : current;
    _tipTo = livePosition;

    if (reduceMotion || _tipFrom == _tipTo) {
      _tipController.value = 1.0;
      if (_followLocation) _centerIfNewPosition(livePosition);
      return;
    }

    _tipController.duration = Duration(milliseconds: elapsedMs);
    _tipController.forward(from: 0.0);
  }

  Widget _routeLayer(List<LatLng> points, Color color) {
    if (points.length < 2) return const SizedBox.shrink();
    return PolylineLayer(
      polylines: [
        Polyline(
          points: points,
          strokeWidth: 3.5,
          color: color,
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.round,
        ),
      ],
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = TickerMode.valuesOf(context).enabled;
    if (_visible == enabled) return;
    final returning = _visible == false && enabled;
    _visible = enabled;
    _heading.add(enabled ? const StartHeadingTracking() : const StopHeadingTracking());
    if (returning) {
      final points = context.read<RunRouteMapCubit>().state.points;
      if (points.isNotEmpty) {
        _tipFrom = _tipTo = points.last;
        _lastFixAt = null;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _visible == true) _centerIfNewPosition(_currentTip);
        });
      }
    }
  }

  void _onTipTick() {
    if (!mounted || !_followLocation) return;
    final tip = _currentTip;
    if (tip == null) return;
    _centerIfNewPosition(tip);
  }

  @override
  void initState() {
    super.initState();
    _heading = context.read<CreateHeadingBloc>()();
    _tipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..addListener(_onTipTick);
    _rotationTicker = createTicker(_onRotationTick);
    final initialStatus = context.read<RunTrackerCubit>().state.status;
    _isActivityActive =
        initialStatus == 'running' || initialStatus == 'paused';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Fetch a fresh GPS fix immediately on screen open.
      context.read<RunTrackerCubit>().fetchInitialLocation();

      // If position was already known from app startup, center now.
      _centerIfNewPosition(_currentPosition());
    });

    // Safety net: after 12 s, force the locating overlay off regardless of
    // whether GPS resolved. This prevents the radar from showing forever
    // in GPS-denied environments (indoors, airplane mode, simulator).
    Future.delayed(const Duration(seconds: 12), () {
      if (mounted && !_locationTimedOut) {
        setState(() => _locationTimedOut = true);
      }
    });
  }

  /// Returns the best available position: route points > tracker state > widget prop.
  LatLng? _currentPosition() {
    final points = context.read<RunRouteMapCubit>().state.points;
    if (points.isNotEmpty) return points.last;
    final pos = context.read<RunTrackerCubit>().state.initialPosition;
    if (pos != null) return LatLng(pos.latitude, pos.longitude);
    return widget.initialLocation;
  }

  void _setTargetMapRotation(double degrees, {required bool reduceMotion}) {
    final normalized = HeadingFusion.normalizeDegrees(degrees);
    final delta = HeadingFusion.shortestAngleDelta(
      _currentMapRotation,
      normalized,
    );
    if (delta.abs() < 0.3) return;
    _targetMapRotation = _currentMapRotation + delta;

    if (reduceMotion) {
      _rotationTicker.stop();
      _currentMapRotation = _targetMapRotation;
      _applyMapRotation(_currentMapRotation);
      return;
    }

    if (!_rotationTicker.isActive) {
      _lastRotationTick = Duration.zero;
      _rotationTicker.start();
    }
  }

  void _onRotationTick(Duration elapsed) {
    if (!mounted || !_followLocation) {
      _rotationTicker.stop();
      return;
    }
    final dt = _lastRotationTick == Duration.zero
        ? 1 / 60.0
        : ((elapsed - _lastRotationTick).inMicroseconds / 1e6).clamp(
            0.001,
            0.05,
          );
    _lastRotationTick = elapsed;

    final remaining = _targetMapRotation - _currentMapRotation;
    if (remaining.abs() < 0.2) {
      _currentMapRotation = _targetMapRotation;
      _rotationTicker.stop();
      _applyMapRotation(_currentMapRotation);
      return;
    }

    final t = 1.0 - math.exp(-10.0 * dt);
    _currentMapRotation += remaining * t;
    _applyMapRotation(_currentMapRotation);
  }

  void _applyMapRotation(double degrees) {
    try {
      _mapController.rotate(degrees);
    } catch (_) {
      // Controller not ready yet — will be handled on next frame.
    }
  }

  /// Moves the camera to [pos] if it differs from the last centered position.
  void _centerIfNewPosition(LatLng? pos) {
    if (pos == null || !_followLocation) return;
    if (_lastCenteredAt == pos) return;
    try {
      final zoom = _lastCenteredAt == null
          ? _runningZoom
          : _mapController.camera.zoom;
      _mapController.moveAndRotate(pos, zoom, _currentMapRotation);
      _lastCenteredAt = pos;
    } catch (_) {
      // Controller not ready yet — will be handled on next rebuild.
    }
  }

  @override
  void dispose() {
    _rotationTicker.dispose();
    _heading.close();
    _tipController.removeListener(_onTipTick);
    _tipController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Widget _buildTileLayer(Brightness brightness) {
    final tileLayer = TileLayer(
      urlTemplate: _osmTileUrl,
      tileProvider: NetworkTileProvider(),
      userAgentPackageName: 'com.trailhead.mobile',
    );

    const grayscaleMatrix = ColorFilter.matrix([
      0.299, 0.587, 0.114, 0, 0,
      0.299, 0.587, 0.114, 0, 0,
      0.299, 0.587, 0.114, 0, 0,
      0,     0,     0,     1, 0,
    ]);

    final greyed = ColorFiltered(colorFilter: grayscaleMatrix, child: tileLayer);

    if (brightness == Brightness.dark) {
      return ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          -1, 0, 0, 0, 255,
           0,-1, 0, 0, 255,
           0, 0,-1, 0, 255,
           0, 0, 0, 1,   0,
        ]),
        child: greyed,
      );
    }

    return greyed;
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _heading,
      child: MultiBlocListener(
        listeners: [
          BlocListener<RunRouteMapCubit, RunRouteMapState>(
            listenWhen: (before, after) =>
                before.recenterVersion != after.recenterVersion,
            listener: (context, _) => _recenter(),
          ),
          BlocListener<RunRouteMapCubit, RunRouteMapState>(
            listenWhen: (before, after) =>
                before.points.length != after.points.length ||
                (after.points.isNotEmpty &&
                    (before.points.isEmpty ||
                        before.points.last != after.points.last)),
            listener: (context, routeState) {
              if (_visible == false && routeState.points.isNotEmpty) return;
              _updateCachedRoute(routeState.points);
              if (routeState.points.isNotEmpty) {
                _animateToPosition(
                  routeState.points.last,
                  reduceMotion: MediaQuery.disableAnimationsOf(context),
                );
              }
            },
          ),
          BlocListener<RunTrackerCubit, RunTrackerState>(
            listenWhen: (before, after) => before.status != after.status,
            listener: (context, trackerState) {
              final active =
                  trackerState.status == 'running' ||
                  trackerState.status == 'paused';
              _isActivityActive = active;
              if (!_followLocation) return;
              final reduceMotion = MediaQuery.disableAnimationsOf(context);
              if (active) {
                final heading = _heading.state;
                if (heading.hasHeading) {
                  _setTargetMapRotation(
                    -heading.userHeadingDegrees,
                    reduceMotion: reduceMotion,
                  );
                }
              } else {
                _setTargetMapRotation(0.0, reduceMotion: reduceMotion);
              }
            },
          ),
          BlocListener<HeadingBloc, HeadingState>(
            listenWhen: (before, after) =>
                after.hasHeading &&
                before.userHeadingDegrees != after.userHeadingDegrees,
            listener: (context, headingState) {
              if (!_isActivityActive || !_followLocation || _visible == false) {
                return;
              }
              _setTargetMapRotation(
                -headingState.userHeadingDegrees,
                reduceMotion: MediaQuery.disableAnimationsOf(context),
              );
            },
          ),
        ],
        child: Builder(builder: _buildMap),
      ),
    );
  }

  void _recenter() {
    _followLocation = true;
    _lastCenteredAt = null;
    final position = _currentPosition();
    if (position == null) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final desiredRotation = (_isActivityActive && _heading.state.hasHeading)
        ? -_heading.state.userHeadingDegrees
        : 0.0;
    try {
      _mapController.move(position, _runningZoom);
      _lastCenteredAt = position;
      _setTargetMapRotation(desiredRotation, reduceMotion: reduceMotion);
    } catch (_) {
      // The map may still be attaching during a tab change.
    }
  }

  Widget _buildMap(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final brightness = Theme.of(context).brightness;
    final visible = _visible == true;
    final points = context.select((RunRouteMapCubit cubit) =>
        visible ? cubit.state.points : null) ?? context.read<RunRouteMapCubit>().state.points;
    final trackerState = context.select((RunTrackerCubit tracker) => visible ? (
      position: tracker.state.initialPosition,
      permissionsChecked: tracker.state.permissionsChecked,
      permissionsGranted: tracker.state.permissionsGranted,
    ) : null);
    final fallback = context.read<RunTrackerCubit>().state;

    // ── Derive the current user position ──────────────────────────────────
    // Priority: live GPS route > initialPosition from state > widget prop.
    final trackerPos = trackerState?.position ?? fallback.initialPosition;
    final LatLng? livePosition = points.isNotEmpty
        ? points.last
        : (trackerPos != null
            ? LatLng(trackerPos.latitude, trackerPos.longitude)
            : widget.initialLocation);

    _updateCachedRoute(points);
    if (_tipTo == null && livePosition != null) {
      _tipFrom = livePosition;
      _tipTo = livePosition;
      _tipController.value = 1.0;
    }

    if (_followLocation && livePosition != null && _lastCenteredAt == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _centerIfNewPosition(livePosition);
      });
    }

    final initialCenter = livePosition ?? _defaultCenter;
    final initialZoom = livePosition != null ? _runningZoom : _defaultZoom;

    // Show the locating overlay only when permissions are confirmed and granted, but fix is still pending.
    // Also hides after 12 s regardless (safety timeout for GPS-denied environments).
    final isLocating = !_locationTimedOut &&
        (trackerState?.permissionsChecked ?? fallback.permissionsChecked) &&
        (trackerState?.permissionsGranted ?? fallback.permissionsGranted) &&
        livePosition == null;
    if (_tileBrightness != brightness) {
      _tiles = _buildTileLayer(brightness);
      _tileBrightness = brightness;
    }
    if (isLocating) _radarFading = true;
    final isLocated = livePosition != null;
    final double fallbackHeading =
        (trackerPos != null && trackerPos.heading.isFinite && trackerPos.heading >= 0)
            ? trackerPos.heading
            : (points.length >= 2
                ? TrackingCalcs.calculateBearing(
                    points[points.length - 2].latitude,
                    points[points.length - 2].longitude,
                    points.last.latitude,
                    points.last.longitude,
                  )
                : 0.0);
    return ClipRect(
      child: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: initialZoom,
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture) {
                  _followLocation = false;
                  _rotationTicker.stop();
                  _currentMapRotation = camera.rotation;
                }
                context.read<HeadingBloc>().add(
                  MapCameraBearingChanged(-camera.rotation),
                );
              },
              // Prevent zooming out to world-wrap level (which duplicates
              // markers) and zooming too far in past useful detail.
              minZoom: 3.0,
              maxZoom: 19.0,
              interactionOptions: const InteractionOptions(
                // Disable rotation — it has no use case here and causes the
                // confusing tilted-world view visible in the screenshot.
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
            ),
            children: [
              _tiles,

              // Reuse the projected, zoom-simplified prefix between GPS fixes.
              // Only the final two-point segment changes on animation ticks.
              AnimatedBuilder(
                animation: _tipController,
                child: _routeLayer(_cachedPrefixSmooth, colors.accent),
                builder: (context, prefix) {
                  final tip = _currentTip;
                  final markerPoint = tip ?? livePosition;
                  final moving = _tipController.value < 1 && tip != null;
                  return Stack(
                    children: [
                      if (points.length >= 2)
                        moving ? prefix! : _routeLayer(_cachedFullSmooth, colors.accent),
                      if (moving && _cachedPrefixSmooth.isNotEmpty)
                        _routeLayer([_cachedPrefixSmooth.last, tip], colors.accent),
                      if (isLocated && markerPoint != null)
                        MarkerLayer(
                          key: const ValueKey('live-position'),
                          markers: [
                            Marker(
                              point: markerPoint,
                              width: 72,
                              height: 72,
                              child: BlocBuilder<HeadingBloc, HeadingState>(
                                builder: (_, heading) => LocatedMarker(
                                  color: colors.accent,
                                  headingDegrees: heading.hasHeading
                                      ? heading.pointerRotationDegrees
                                      : fallbackHeading,
                                  accuracyDegrees: heading.accuracyDegrees,
                                  isGpsHeading: heading.isGpsHeading,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  );
                },
              ),
            ],
          ),

          // ── LOCATING OVERLAY ─────────────────────────────────────────────
          // Full-canvas radar sweep while GPS fix is pending.
          // Fades out smoothly (700 ms) once a position is acquired.
          AnimatedOpacity(
            duration: const Duration(milliseconds: 700),
            opacity: isLocating ? 1.0 : 0.0,
            onEnd: () {
              if (!isLocating && mounted) setState(() => _radarFading = false);
            },
            child: IgnorePointer(
              child: TickerMode(
                enabled: isLocating || _radarFading,
                child: LocatingOverlay(color: colors.accent),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
