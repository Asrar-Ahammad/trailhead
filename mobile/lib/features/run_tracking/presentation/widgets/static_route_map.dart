import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import '../../../../shared/theme/app_colors.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/route_polyline_smoother.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_use_case_calculations.dart';

/// Static, read-only route map shown after a run is completed.
///
/// Renders the full route polyline, Strava-style kilometer/milestone markers,
/// green start marker, and coral finish flag.
///
/// [points] must be in chronological order (start → end).
class StaticRouteMap extends StatefulWidget {
  const StaticRouteMap({
    super.key,
    required this.points,
    this.showBaseMap = true,
    this.showMarkers = true,
    this.showKilometerMarkers = true,
    this.useMiles = false,
    this.padding = const EdgeInsets.all(32.0),
    this.animationProgress,
    this.routeAnimation,
    this.isMonochrome = false,
    this.isSatellite = false,
    this.interactive = false,
    this.routeColor,
    this.borderRadius = 12.0,
    this.brightnessOverride,
    this.tilesLoadedNotifier,
  });

  final List<LatLng> points;
  final bool showBaseMap;
  final bool showMarkers;
  final bool showKilometerMarkers;
  final bool useMiles;
  final EdgeInsets padding;
  final double? animationProgress;
  final Animation<double>? routeAnimation;
  final bool isMonochrome;
  final bool isSatellite;
  final bool interactive;
  final Color? routeColor;
  final double borderRadius;
  final Brightness? brightnessOverride;
  final ValueNotifier<bool>? tilesLoadedNotifier;

  @override
  State<StaticRouteMap> createState() => _StaticRouteMapState();
}

class _StaticRouteMapState extends State<StaticRouteMap> {
  // Single free OSM tile URL — no API key needed.
  static const String _osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String _satelliteTileUrl =
      'https://mt1.google.com/vt/lyrs=s&x={x}&y={y}&z={z}';

  late List<LatLng> _smoothedAll;
  LatLngBounds? _bounds;

  @override
  void initState() {
    super.initState();
    _recomputeGeometry();
  }

  @override
  void didUpdateWidget(covariant StaticRouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.points, widget.points) &&
        (oldWidget.points.length != widget.points.length ||
            (widget.points.isNotEmpty &&
                (oldWidget.points.first != widget.points.first ||
                    oldWidget.points.last != widget.points.last)))) {
      _recomputeGeometry();
    }
  }

  void _recomputeGeometry() {
    _bounds = _fitBounds();
    _smoothedAll = smoothRoutePolyline(widget.points);
  }

  /// Builds the tile layer with optional satellite, monochrome, or dark mode filtering.
  Widget _buildTileLayer(Brightness brightness) {
    final urlTemplate = widget.isSatellite ? _satelliteTileUrl : _osmTileUrl;
    final Widget tileLayer = widget.tilesLoadedNotifier != null
        ? _TrackedTileLayer(
            urlTemplate: urlTemplate,
            tilesLoadedNotifier: widget.tilesLoadedNotifier!,
          )
        : TileLayer(
            urlTemplate: urlTemplate,
            tileProvider: NetworkTileProvider(),
            userAgentPackageName: 'com.trailhead.mobile',
          );

    if (widget.isSatellite) {
      return tileLayer;
    }

    if (widget.isMonochrome) {
      if (brightness == Brightness.dark) {
        // High-contrast dark monochrome (grayscale inverted)
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            -0.2126, -0.7152, -0.0722, 0, 240,
            -0.2126, -0.7152, -0.0722, 0, 240,
            -0.2126, -0.7152, -0.0722, 0, 240,
             0,       0,       0,      1, 0,
          ]),
          child: tileLayer,
        );
      } else {
        // Crisp light grayscale monochrome
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0.2126, 0.7152, 0.0722, 0, 0,
            0,      0,      0,      1, 0,
          ]),
          child: tileLayer,
        );
      }
    }

    if (brightness == Brightness.dark) {
      return ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          -1,  0,  0, 0, 255,
           0, -1,  0, 0, 255,
           0,  0, -1, 0, 255,
           0,  0,  0, 1,   0,
        ]),
        child: tileLayer,
      );
    }
    return tileLayer;
  }


  /// Computes a [LatLngBounds] that fits all [points] with padding.
  /// Returns null if there are fewer than 2 distinct points (zero-area bounds
  /// would cause an infinite zoom crash in flutter_map).
  LatLngBounds? _fitBounds() {
    if (widget.points.length < 2) return null;
    final bounds = LatLngBounds.fromPoints(widget.points);
    // Guard against zero-area bounds (all points identical)
    if (bounds.north == bounds.south && bounds.east == bounds.west) return null;
    return bounds;
  }

  /// Calculates exact milestone coordinates along the path (e.g. 1 km, 2 km...).
  List<_MilestonePoint> _calculateMilestones(List<LatLng> pts) {
    if (pts.length < 2) return const [];
    final intervalM = widget.useMiles ? 1609.344 : 1000.0;
    final milestones = <_MilestonePoint>[];
    double accumulatedM = 0.0;
    int nextMilestone = 1;

    for (int i = 1; i < pts.length; i++) {
      final prev = pts[i - 1];
      final curr = pts[i];
      final dist = TrackingCalcs.calculateDistance(
        prev.latitude,
        prev.longitude,
        curr.latitude,
        curr.longitude,
      );

      final nextTargetM = nextMilestone * intervalM;
      if (accumulatedM + dist >= nextTargetM) {
        final excess = nextTargetM - accumulatedM;
        final fraction = (dist > 0.001) ? (excess / dist).clamp(0.0, 1.0) : 0.0;
        final lat = prev.latitude + (curr.latitude - prev.latitude) * fraction;
        final lng = prev.longitude + (curr.longitude - prev.longitude) * fraction;

        milestones.add(_MilestonePoint(
          number: nextMilestone,
          point: LatLng(lat, lng),
        ));
        nextMilestone++;
      }
      accumulatedM += dist;
    }
    return milestones;
  }

  List<LatLng> _sliceSmoothedForProgress(double? progress) {
    if (progress == null || progress >= 1.0 || _smoothedAll.length < 2) {
      return _smoothedAll;
    }
    final p = progress.clamp(0.0, 1.0);
    final exact = (_smoothedAll.length - 1) * p;
    final whole = exact.floor();
    final frac = exact - whole;
    final base = _smoothedAll.sublist(0, whole + 1);
    if (whole + 1 < _smoothedAll.length && frac > 0) {
      final a = _smoothedAll[whole];
      final b = _smoothedAll[whole + 1];
      return [
        ...base,
        LatLng(
          a.latitude + (b.latitude - a.latitude) * frac,
          a.longitude + (b.longitude - a.longitude) * frac,
        ),
      ];
    }
    return base;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final brightness =
        widget.brightnessOverride ?? Theme.of(context).brightness;

    if (widget.points.isEmpty) {
      return _EmptyMapPlaceholder(colors: colors);
    }

    final bounds = _bounds;
    final center = bounds != null
        ? LatLng(
            (bounds.north + bounds.south) / 2,
            (bounds.east + bounds.west) / 2,
          )
        : widget.points.first;

    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: FlutterMap(
        options: MapOptions(
          initialCameraFit: bounds != null
              ? CameraFit.bounds(
                  bounds: bounds,
                  padding: widget.padding,
                  maxZoom: 18,
                )
              : null,
          initialCenter: center,
          initialZoom: 15.0, // used when bounds is null (single/identical points)
          backgroundColor: Colors.transparent,
          interactionOptions: InteractionOptions(
            flags: widget.interactive
                ? InteractiveFlag.drag | InteractiveFlag.pinchZoom |
                    InteractiveFlag.doubleTapZoom
                : InteractiveFlag.none,
          ),
        ),
        children: [
          if (widget.showBaseMap) _buildTileLayer(brightness),

          if (widget.routeAnimation != null)
            AnimatedBuilder(
              animation: widget.routeAnimation!,
              builder: (context, _) => _buildAnimatedOverlays(
                colors,
                widget.routeAnimation!.value,
              ),
            )
          else
            _buildAnimatedOverlays(colors, widget.animationProgress),

          // Start marker (Green circle with white inner dot)
          if (widget.showMarkers)
            MarkerLayer(
              markers: [
                Marker(
                  point: widget.points.first,
                  width: 22,
                  height: 22,
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.success,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.surface,
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.45),
                          blurRadius: 4,
                          offset: const Offset(0, 1.5),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildAnimatedOverlays(AppColors colors, double? progress) {
    final animatedPolylinePoints = _sliceSmoothedForProgress(progress);
    final isComplete = progress == null || progress >= 1.0;

    return Stack(
      children: [
        if (animatedPolylinePoints.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(
                points: animatedPolylinePoints,
                strokeWidth: 3.5,
                color: widget.routeColor ?? colors.accent,
                strokeCap: StrokeCap.round,
                strokeJoin: StrokeJoin.round,
              ),
            ],
          ),
        if (widget.showMarkers && widget.showKilometerMarkers && isComplete)
          MarkerLayer(
            markers: [
              ..._calculateMilestones(widget.points).map(
                (m) => Marker(
                  point: m.point,
                  width: 22,
                  height: 22,
                  child: Container(
                    decoration: BoxDecoration(
                      color: colors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.textPrimary,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.5),
                          blurRadius: 4,
                          offset: const Offset(0, 1.5),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        '${m.number}',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: colors.textPrimary,
                          height: 1.0,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        if (widget.showMarkers && !isComplete && animatedPolylinePoints.isNotEmpty)
          MarkerLayer(
            markers: [
              Marker(
                point: animatedPolylinePoints.last,
                width: 14,
                height: 14,
                child: Container(
                  decoration: BoxDecoration(
                    color: widget.routeColor ?? colors.accent,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.surface, width: 2.5),
                  ),
                ),
              ),
            ],
          ),
        if (widget.showMarkers && widget.points.length > 1 && isComplete)
          MarkerLayer(
            markers: [
              Marker(
                point: widget.points.last,
                width: 24,
                height: 24,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.surface,
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.5),
                        blurRadius: 4,
                        offset: const Offset(0, 1.5),
                      ),
                    ],
                  ),
                  child: const ClipOval(
                    child: CustomPaint(
                      size: Size(20, 20),
                      painter: _CheckerboardPainter(),
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// Shown when no GPS points are available (e.g. treadmill run, GPS denied).
class _EmptyMapPlaceholder extends StatelessWidget {
  const _EmptyMapPlaceholder({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      alignment: Alignment.center,
      child: Text(
        'No route recorded',
        style: TextStyle(
          color: colors.textSecondary,
          fontSize: 14,
        ),
      ),
    );
  }
}

class _MilestonePoint {
  final int number;
  final LatLng point;

  const _MilestonePoint({
    required this.number,
    required this.point,
  });
}

/// Custom painter rendering a classic racing finish line checkerboard pattern.
class _CheckerboardPainter extends CustomPainter {
  const _CheckerboardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const divisions = 4;
    final cellW = size.width / divisions;
    final cellH = size.height / divisions;

    final paintLight = Paint()..color = Colors.white;
    final paintDark = Paint()..color = Colors.black;

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paintLight);

    for (int row = 0; row < divisions; row++) {
      for (int col = 0; col < divisions; col++) {
        if ((row + col) % 2 == 1) {
          canvas.drawRect(
            Rect.fromLTWH(col * cellW, row * cellH, cellW, cellH),
            paintDark,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CheckerboardPainter oldDelegate) => false;
}

class _TrackedTileLayer extends StatefulWidget {
  const _TrackedTileLayer({
    required this.urlTemplate,
    required this.tilesLoadedNotifier,
  });

  final String urlTemplate;
  final ValueNotifier<bool> tilesLoadedNotifier;

  @override
  State<_TrackedTileLayer> createState() => _TrackedTileLayerState();
}

class _TrackedTileLayerState extends State<_TrackedTileLayer> {
  final Set<TileCoordinates> _pendingTiles = <TileCoordinates>{};
  bool _seenAnyTile = false;
  bool _notifyScheduled = false;

  @override
  void initState() {
    super.initState();
    _resetTracking();
  }

  @override
  void didUpdateWidget(covariant _TrackedTileLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.urlTemplate != widget.urlTemplate) {
      _resetTracking();
    }
  }

  void _resetTracking() {
    _pendingTiles.clear();
    _seenAnyTile = false;
    if (widget.tilesLoadedNotifier.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pendingTiles.isNotEmpty) {
          widget.tilesLoadedNotifier.value = false;
        }
      });
    }
  }

  void _scheduleNotify() {
    if (_notifyScheduled) return;
    _notifyScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _notifyScheduled = false;
      if (!mounted) return;
      final ready = _seenAnyTile && _pendingTiles.isEmpty;
      if (widget.tilesLoadedNotifier.value != ready) {
        widget.tilesLoadedNotifier.value = ready;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return TileLayer(
      urlTemplate: widget.urlTemplate,
      tileProvider: NetworkTileProvider(),
      userAgentPackageName: 'com.trailhead.mobile',
      tileBuilder: (context, tileWidget, tile) {
        _seenAnyTile = true;
        if (tile.readyToDisplay || tile.loadError) {
          _pendingTiles.remove(tile.coordinates);
        } else {
          _pendingTiles.add(tile.coordinates);
        }
        _scheduleNotify();
        return tileWidget;
      },
    );
  }
}
