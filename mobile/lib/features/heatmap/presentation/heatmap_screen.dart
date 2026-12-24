import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import '../domain/heatmap_entity_route.dart';
import '../domain/heatmap_use_case_build_heatmap.dart';
import '../state_management/heatmap_bloc_map.dart';
import 'widgets/heatmap_palette.dart';
import 'widgets/heatmap_widget_filter_bar.dart';
import 'widgets/heatmap_widget_route_dropdown.dart';

/// Full-screen interactive multi-color activity heat map.
class HeatmapScreen extends StatelessWidget {
  const HeatmapScreen({super.key});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => context.read<CreateHeatmapBloc>()()..add(const LoadHeatmap()),
    child: const _HeatmapContent(),
  );
}

class _HeatmapContent extends StatefulWidget {
  const _HeatmapContent();

  @override
  State<_HeatmapContent> createState() => _HeatmapContentState();
}

class _HeatmapContentState extends State<_HeatmapContent> {
  final MapController _mapController = MapController();
  bool _hasFittedInitial = false;
  Brightness? _tileBrightness;
  Widget? _tiles;
  Timer? _boundsDebounce;
  LatLngBounds? _visibleBounds;
  double _currentZoom = 13.0;
  List<HeatmapSegment>? _cachedSourceSegments;
  LatLngBounds? _cachedBounds;
  List<Polyline> _cachedPolylines = const [];

  static const LatLng _defaultCenter = LatLng(20.0, 0.0);
  static const String _osmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String _topoTileUrl =
      'https://tile.opentopomap.org/{z}/{x}/{y}.png';
  static const String _satelliteTileUrl =
      'https://mt1.google.com/vt/lyrs=s&x={x}&y={y}&z={z}';

  HeatmapMapType _mapType = HeatmapMapType.standard;
  HeatmapMapType? _cachedMapType;
  HeatmapRouteMatch? _renderedRoute;
  bool _drawerMounted = false;

  @override
  void dispose() {
    _boundsDebounce?.cancel();
    _mapController.dispose();
    super.dispose();
  }

  void _scheduleBoundsUpdate(LatLngBounds bounds, double zoom) {
    _currentZoom = zoom;
    _boundsDebounce?.cancel();
    _boundsDebounce = Timer(const Duration(milliseconds: 120), () {
      if (!mounted) return;
      setState(() => _visibleBounds = bounds);
    });
  }

  Widget _buildTileLayer(Brightness brightness, HeatmapMapType mapType) {
    final url = switch (mapType) {
      HeatmapMapType.standard || HeatmapMapType.color => _osmTileUrl,
      HeatmapMapType.topo => _topoTileUrl,
      HeatmapMapType.satellite => _satelliteTileUrl,
    };

    final tileLayer = TileLayer(
      key: ValueKey(mapType),
      urlTemplate: url,
      tileProvider: NetworkTileProvider(),
      userAgentPackageName: 'com.trailhead.mobile',
      maxNativeZoom: mapType == HeatmapMapType.topo ? 17 : 19,
    );

    if (mapType != HeatmapMapType.standard) {
      if (brightness == Brightness.dark && mapType == HeatmapMapType.color) {
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.82, 0,    0,    0, 0,
            0,    0.82, 0,    0, 0,
            0,    0,    0.82, 0, 0,
            0,    0,    0,    1, 0,
          ]),
          child: tileLayer,
        );
      }
      return tileLayer;
    }

    const grayscaleMatrix = ColorFilter.matrix([
      0.299, 0.587, 0.114, 0, 0,
      0.299, 0.587, 0.114, 0, 0,
      0.299, 0.587, 0.114, 0, 0,
      0,     0,     0,     1, 0,
    ]);

    final greyed = ColorFiltered(colorFilter: grayscaleMatrix, child: tileLayer);
    if (brightness == Brightness.dark) {
      // Invert and dim so roads/labels stay legible but routes pop brightly.
      return ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          -0.52, 0,     0,     0, 145,
          0,    -0.52,  0,     0, 145,
          0,     0,    -0.52,  0, 145,
          0,     0,     0,     1,   0,
        ]),
        child: greyed,
      );
    }
    return ColorFiltered(
      colorFilter: const ColorFilter.matrix([
        0.72, 0,    0,    0, 72,
        0,    0.72, 0,    0, 72,
        0,    0,    0.72, 0, 72,
        0,    0,    0,    1,  0,
      ]),
      child: greyed,
    );
  }

  Future<void> _openMapTypePicker(BuildContext context, AppColors colors) async {
    context.read<HapticsCubit>().lightImpact();
    final picked = await AppNavigator.bottomSheet<HeatmapMapType>(
      context,
      (_) => _MapTypeSheet(colors: colors, current: _mapType),
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.35),
    );
    if (picked != null && picked != _mapType && mounted) {
      setState(() => _mapType = picked);
    }
  }

  /// Fits camera bounds. When [preferLatestCluster] is true and routes span
  /// far apart (e.g. multiple cities), zooms to the most recent activity area
  /// so actual street routes are immediately visible.
  void _fitBounds(
    HeatmapData data, {
    List<HeatmapRoute> allRoutes = const [],
    bool preferLatestCluster = false,
  }) {
    if (!data.hasBounds) return;

    double minLat = data.minLat!;
    double maxLat = data.maxLat!;
    double minLng = data.minLng!;
    double maxLng = data.maxLng!;

    final spansWide =
        (maxLat - minLat).abs() > 0.2 || (maxLng - minLng).abs() > 0.2;
    if (preferLatestCluster && spansWide && allRoutes.isNotEmpty) {
      final anchor = allRoutes.first.points.first;
      const clusterRadiusDeg = 0.06; // ~6 km neighborhood cluster
      double cMinLat = anchor.latitude;
      double cMaxLat = anchor.latitude;
      double cMinLng = anchor.longitude;
      double cMaxLng = anchor.longitude;
      for (final route in allRoutes) {
        if (route.points.isEmpty) continue;
        final first = route.points.first;
        if ((first.latitude - anchor.latitude).abs() <= clusterRadiusDeg &&
            (first.longitude - anchor.longitude).abs() <= clusterRadiusDeg) {
          for (final p in route.points) {
            if (p.latitude < cMinLat) cMinLat = p.latitude;
            if (p.latitude > cMaxLat) cMaxLat = p.latitude;
            if (p.longitude < cMinLng) cMinLng = p.longitude;
            if (p.longitude > cMaxLng) cMaxLng = p.longitude;
          }
        }
      }
      minLat = cMinLat;
      maxLat = cMaxLat;
      minLng = cMinLng;
      maxLng = cMaxLng;
    }

    final sw = LatLng(minLat, minLng);
    final ne = LatLng(maxLat, maxLng);
    try {
      if ((maxLat - minLat).abs() < 0.0008 &&
          (maxLng - minLng).abs() < 0.0008) {
        _mapController.move(sw, 15.5);
        return;
      }
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds(sw, ne),
          padding: const EdgeInsets.fromLTRB(48, 120, 48, 160),
          maxZoom: 16.5,
        ),
      );
    } catch (_) {
      // Map may still be attaching.
    }
  }

  List<Polyline> _getPolylines(List<HeatmapSegment> allSegments) {
    final bounds = _visibleBounds;
    if (identical(_cachedSourceSegments, allSegments) &&
        _cachedBounds == bounds) {
      return _cachedPolylines;
    }

    final segments = bounds != null
        ? cullSegmentsToBounds(
            allSegments,
            south: bounds.south,
            north: bounds.north,
            west: bounds.west,
            east: bounds.east,
          )
        : allSegments;

    final outerGlow = <Polyline>[];
    final innerGlow = <Polyline>[];
    final core = <Polyline>[];

    for (final segment in segments) {
      final color = HeatmapPalette.forLevel(segment.heatLevel);
      final width = HeatmapPalette.strokeWidthForLevel(segment.heatLevel);
      final opacity = HeatmapPalette.opacityForLevel(segment.heatLevel);

      // Subtle soft thermal halo so smoothed routes look crisp without heavy bloom.
      outerGlow.add(
        Polyline(
          points: segment.points,
          strokeWidth: width * 2.4,
          color: color.withValues(alpha: 0.04 + segment.heatLevel * 0.02),
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.round,
        ),
      );

      innerGlow.add(
        Polyline(
          points: segment.points,
          strokeWidth: width * 1.45,
          color: color.withValues(alpha: 0.12 + segment.heatLevel * 0.04),
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.round,
        ),
      );

      core.add(
        Polyline(
          points: segment.points,
          strokeWidth: width * 0.9,
          color: color.withValues(alpha: opacity),
          strokeCap: StrokeCap.round,
          strokeJoin: StrokeJoin.round,
        ),
      );
    }

    _cachedSourceSegments = allSegments;
    _cachedBounds = bounds;
    _cachedPolylines = [...outerGlow, ...innerGlow, ...core];
    return _cachedPolylines;
  }

  void _handleMapTap(BuildContext context, LatLng point) {
    final zoom = _mapController.camera.zoom;
    // Generous thumb-friendly tap radius (~60 m at zoom 15, >=30 m zoomed in).
    final toleranceMeters = 60.0 * math.pow(2.0, (15.0 - zoom).clamp(-1.0, 6.0));
    context.read<HapticsCubit>().lightImpact();
    context.read<HeatmapBloc>().add(
      SelectRouteAtPoint(point, toleranceMeters: toleranceMeters.toDouble()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final brightness = Theme.of(context).brightness;
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final unit = RunFormatUtils.getUnitString(useMiles);
    final isDark = brightness == Brightness.dark;

    if (_tileBrightness != brightness ||
        _cachedMapType != _mapType ||
        _tiles == null) {
      _tiles = _buildTileLayer(brightness, _mapType);
      _tileBrightness = brightness;
      _cachedMapType = _mapType;
    }

    return BlocConsumer<HeatmapBloc, HeatmapState>(
      listener: (context, state) {
        if (state.selectedRoute != null) {
          if (!identical(_renderedRoute, state.selectedRoute) ||
              !_drawerMounted) {
            setState(() {
              _renderedRoute = state.selectedRoute;
              _drawerMounted = true;
            });
          }
        }
        if (!state.loading && state.data.hasBounds && !_hasFittedInitial) {
          _hasFittedInitial = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _fitBounds(
                state.data,
                allRoutes: state.allRoutes,
                preferLatestCluster: true,
              );
            }
          });
        }
      },
      builder: (context, state) {
        final data = state.data;
        final initialCenter = data.hasBounds
            ? LatLng(
                (data.minLat! + data.maxLat!) * 0.5,
                (data.minLng! + data.maxLng!) * 0.5,
              )
            : _defaultCenter;

        return Scaffold(
          backgroundColor: colors.background,
          body: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: initialCenter,
                  initialZoom: data.hasBounds ? 13.0 : 2.5,
                  minZoom: 2.0,
                  maxZoom: 18.5,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onTap: (_, point) => _handleMapTap(context, point),
                  onPositionChanged: (camera, _) =>
                      _scheduleBoundsUpdate(camera.visibleBounds, camera.zoom),
                ),
                children: [
                  _tiles!,
                  if (data.segments.isNotEmpty)
                    PolylineLayer(polylines: _getPolylines(data.segments)),
                  if (_currentZoom < 12.5 && state.allRoutes.isNotEmpty)
                    MarkerLayer(
                      markers: [
                        for (final route in state.allRoutes)
                          if (route.points.isNotEmpty)
                            Marker(
                              point: route.points.first,
                              width: 24,
                              height: 24,
                              child: GestureDetector(
                                onTap: () {
                                  context.read<HapticsCubit>().lightImpact();
                                  _mapController.move(route.points.first, 15.5);
                                  context.read<HeatmapBloc>().add(
                                    SelectRouteAtPoint(
                                      route.points.first,
                                      toleranceMeters: 80.0,
                                    ),
                                  );
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: HeatmapPalette.forLevel(0)
                                        .withValues(alpha: 0.30),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      color: HeatmapPalette.forLevel(0),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.8,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                      ],
                    ),
                  if (state.selectedPoint case final selectedPoint?)
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: selectedPoint,
                          width: 24,
                          height: 24,
                          child: Container(
                            decoration: BoxDecoration(
                              color: colors.accent,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 3,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.35),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (state.loading)
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.border),
                    ),
                    child: CircularProgressIndicator(color: colors.accent),
                  ),
                )
              else if (data.isEmpty)
                Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 32),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: colors.border),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          PhosphorIcons.mapTrifold,
                          size: 38,
                          color: colors.textDisabled,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          state.error ??
                              (state.allRoutes.isEmpty
                                  ? 'No GPS routes yet'
                                  : 'No routes in this filter'),
                          textAlign: TextAlign.center,
                          style: AppTextStyles.title(color: colors.textPrimary),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          state.allRoutes.isEmpty
                              ? 'Record an outdoor activity to see your heat map.'
                              : 'Try selecting a wider time range or activity type.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodyMedium(
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              // Floating top bar + heat scale legend
              Positioned(
                top: MediaQuery.paddingOf(context).top + 10,
                left: 16,
                right: 16,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        _GlassIconButton(
                          icon: PhosphorIcons.arrowLeft,
                          colors: colors,
                          isDark: isDark,
                          onTap: () {
                            context.read<HapticsCubit>().lightImpact();
                            AppNavigator.pop(context);
                          },
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.surface.withValues(
                                    alpha: isDark ? 0.72 : 0.84,
                                  ),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: colors.border.withValues(alpha: 0.6),
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'HEAT MAP',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.labelCaps(
                                          color: colors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${data.routeCount} ${data.routeCount == 1 ? 'route' : 'routes'} • ${RunFormatUtils.formatDistance(data.totalDistanceM, useMiles)} $unit',
                                      style: AppTextStyles.label(
                                        color: colors.accent,
                                      ).copyWith(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        _GlassIconButton(
                          icon: PhosphorIcons.cornersOut,
                          colors: colors,
                          isDark: isDark,
                          onTap: () {
                            context.read<HapticsCubit>().lightImpact();
                            _fitBounds(data);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: HeatmapLegendBar(colors: colors)),
                        const SizedBox(width: 10),
                        _GlassIconButton(
                          icon: PhosphorIcons.stack,
                          colors: colors,
                          isDark: isDark,
                          onTap: () => _openMapTypePicker(context, colors),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    HeatmapFilterBar(
                      colors: colors,
                      filter: state.filter,
                    ),
                  ],
                ),
              ),
              // Slide-up route stats bottom drawer (kept mounted during hide)
              if (_drawerMounted && _renderedRoute != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: HeatmapRouteDropdown(
                    colors: colors,
                    route: state.selectedRoute ?? _renderedRoute!,
                    isVisible: state.selectedRoute != null,
                    onClose: () {
                      context.read<HeatmapBloc>().add(
                        const ClearSelectedRoute(),
                      );
                    },
                    onDismissed: () {
                      if (!mounted || state.selectedRoute != null) return;
                      setState(() {
                        _drawerMounted = false;
                        _renderedRoute = null;
                      });
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.colors,
    required this.isDark,
    required this.onTap,
  });

  final IconData icon;
  final AppColors colors;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Material(
          color: colors.surface.withValues(alpha: isDark ? 0.72 : 0.84),
          child: InkWell(
            onTap: onTap,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: colors.border.withValues(alpha: 0.6)),
              ),
              child: Icon(icon, size: 20, color: colors.textPrimary),
            ),
          ),
        ),
      ),
    );
  }
}

enum HeatmapMapType {
  standard('Standard', 'Minimal monochrome', PhosphorIcons.mapTrifold),
  color('Color', 'OpenStreetMap streets', PhosphorIcons.roadHorizon),
  topo('Topo', 'Terrain contours', PhosphorIcons.mountains),
  satellite('Satellite', 'Aerial imagery', PhosphorIcons.globeHemisphereEast);

  const HeatmapMapType(this.label, this.subtitle, this.icon);
  final String label;
  final String subtitle;
  final IconData icon;
}

class _MapTypeSheet extends StatelessWidget {
  const _MapTypeSheet({required this.colors, required this.current});

  final AppColors colors;
  final HeatmapMapType current;

  static final ImageFilter _backdropBlur = ImageFilter.blur(
    sigmaX: 20,
    sigmaY: 20,
  );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.14),
            blurRadius: 28,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: _backdropBlur,
          child: Container(
            padding: EdgeInsets.fromLTRB(22, 10, 22, bottomInset + 22),
            decoration: BoxDecoration(
              color: colors.surface.withValues(alpha: isDark ? 0.88 : 0.94),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : colors.border.withValues(alpha: 0.6),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: colors.textSecondary.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Text(
                  'Choose Map',
                  style: AppTextStyles.headline(
                    color: colors.textPrimary,
                  ).copyWith(fontSize: 20, letterSpacing: -0.3),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    for (var i = 0; i < HeatmapMapType.values.length; i++) ...[
                      if (i > 0) const SizedBox(width: 10),
                      Expanded(
                        child: _MapTypeOption(
                          type: HeatmapMapType.values[i],
                          selected: HeatmapMapType.values[i] == current,
                          colors: colors,
                          isDark: isDark,
                          onTap: () {
                            context.read<HapticsCubit>().lightImpact();
                            AppNavigator.pop(
                              context,
                              HeatmapMapType.values[i],
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapTypeOption extends StatelessWidget {
  const _MapTypeOption({
    required this.type,
    required this.selected,
    required this.colors,
    required this.isDark,
    required this.onTap,
  });

  final HeatmapMapType type;
  final bool selected;
  final AppColors colors;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? colors.accent : Colors.transparent,
                width: 2.2,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: AspectRatio(
                aspectRatio: 1.0,
                child: CustomPaint(
                  painter: _MapSwatchPainter(type: type, isDark: isDark),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            type.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.label(
              color: selected ? colors.accent : colors.textPrimary,
            ).copyWith(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _MapSwatchPainter extends CustomPainter {
  const _MapSwatchPainter({required this.type, required this.isDark});

  final HeatmapMapType type;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final bg = switch (type) {
      HeatmapMapType.standard =>
        isDark ? const Color(0xFF1A1D21) : const Color(0xFFDADDE2),
      HeatmapMapType.color => const Color(0xFFEBE6DC),
      HeatmapMapType.topo => const Color(0xFFEDE8D5),
      HeatmapMapType.satellite => const Color(0xFF162C22),
    };
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);

    switch (type) {
      case HeatmapMapType.standard:
        final line = Paint()
          ..color = isDark
              ? Colors.white.withValues(alpha: 0.22)
              : Colors.black.withValues(alpha: 0.18)
          ..strokeWidth = 2.0;
        canvas.drawLine(Offset(0, h * 0.35), Offset(w, h * 0.22), line);
        canvas.drawLine(Offset(0, h * 0.72), Offset(w, h * 0.62), line);
        canvas.drawLine(Offset(w * 0.42, 0), Offset(w * 0.58, h), line);
      case HeatmapMapType.color:
        canvas.drawRect(
          Rect.fromLTWH(w * 0.55, 0, w * 0.45, h * 0.45),
          Paint()..color = const Color(0xFFCDE6C3),
        );
        canvas.drawRect(
          Rect.fromLTWH(0, h * 0.65, w * 0.42, h * 0.35),
          Paint()..color = const Color(0xFFAAD3DF),
        );
        final road = Paint()
          ..color = Colors.white
          ..strokeWidth = 3.0;
        canvas.drawLine(Offset(0, h * 0.38), Offset(w, h * 0.28), road);
        canvas.drawLine(Offset(w * 0.48, 0), Offset(w * 0.38, h), road);
      case HeatmapMapType.topo:
        final contour = Paint()
          ..color = const Color(0xFF9C845B).withValues(alpha: 0.55)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4;
        for (var i = 1; i <= 3; i++) {
          final r = i * w * 0.18;
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(w * 0.35, h * 0.42),
              width: r * 2.0,
              height: r * 1.4,
            ),
            contour,
          );
        }
        canvas.drawLine(
          Offset(0, h * 0.8),
          Offset(w, h * 0.55),
          Paint()
            ..color = const Color(0xFF6BAED6).withValues(alpha: 0.7)
            ..strokeWidth = 2.5,
        );
      case HeatmapMapType.satellite:
        canvas.drawCircle(
          Offset(w * 0.25, h * 0.3),
          w * 0.36,
          Paint()..color = const Color(0xFF234532),
        );
        canvas.drawCircle(
          Offset(w * 0.8, h * 0.78),
          w * 0.38,
          Paint()..color = const Color(0xFF1A3A4A),
        );
        canvas.drawLine(
          Offset(0, h * 0.62),
          Offset(w, h * 0.35),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.35)
            ..strokeWidth = 1.6,
        );
    }

    // Signature tiny route line so each swatch previews the heat map look.
    final routePath = Path()
      ..moveTo(w * 0.2, h * 0.78)
      ..quadraticBezierTo(w * 0.42, h * 0.46, w * 0.62, h * 0.52)
      ..quadraticBezierTo(w * 0.76, h * 0.56, w * 0.82, h * 0.24);
    canvas.drawPath(
      routePath,
      Paint()
        ..color = HeatmapPalette.forLevel(2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MapSwatchPainter old) =>
      old.type != type || old.isDark != isDark;
}
