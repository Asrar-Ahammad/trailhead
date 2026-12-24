import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/shared/navigation/app_navigator.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';
import 'package:trailhead_mobile/shared/widgets/pressable_scale.dart';
import '../../domain/heatmap_entity_route.dart';
import '../../state_management/heatmap_bloc_map.dart';
import '../heatmap_screen.dart';
import 'heatmap_palette.dart';

/// Preview card in You > Progress displaying a live non-interactive map focused
/// on the most recent activity route, opening [HeatmapScreen] on tap.
class HeatmapPreviewCard extends StatelessWidget {
  const HeatmapPreviewCard({super.key, required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          context.read<CreateHeatmapBloc>()()..add(const LoadHeatmap()),
      child: _HeatmapPreviewCardBody(colors: colors),
    );
  }
}

class _HeatmapPreviewCardBody extends StatelessWidget {
  const _HeatmapPreviewCardBody({required this.colors});

  final AppColors colors;

  static const String _osmTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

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

  /// Computes a tight [LatLngBounds] around the most recent activity route
  /// (plus any nearby routes within ~6 km) so the preview always frames real
  /// street-level geometry.
  LatLngBounds? _recentRouteBounds(List<HeatmapRoute> allRoutes) {
    HeatmapRoute? latest;
    for (final route in allRoutes) {
      if (route.points.length >= 2) {
        latest = route;
        break;
      }
    }
    if (latest == null) return null;

    double minLat = double.infinity;
    double maxLat = -double.infinity;
    double minLng = double.infinity;
    double maxLng = -double.infinity;

    for (final p in latest.points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    // Ensure bounds have non-zero span so CameraFit doesn't over-zoom.
    if ((maxLat - minLat).abs() < 0.0015) {
      minLat -= 0.0012;
      maxLat += 0.0012;
    }
    if ((maxLng - minLng).abs() < 0.0015) {
      minLng -= 0.0012;
      maxLng += 0.0012;
    }

    return LatLngBounds(LatLng(minLat, minLng), LatLng(maxLat, maxLng));
  }

  @override
  Widget build(BuildContext context) {
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final unit = RunFormatUtils.getUnitString(useMiles);
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;

    return BlocBuilder<HeatmapBloc, HeatmapState>(
      builder: (context, state) {
        final data = state.data;
        final routeText = data.routeCount == 1 ? 'route' : 'routes';
        final recentBounds = _recentRouteBounds(state.allRoutes);
        final latestRoute = state.allRoutes
            .where((r) => r.points.length >= 2)
            .firstOrNull;

        return PressableScale(
          onTap: () {
            context.read<HapticsCubit>().lightImpact();
            AppNavigator.push(
              context,
              AppNavigator.materialPageRoute(
                builder: (_) => const HeatmapScreen(),
              ),
            );
          },
          child: Container(
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: colors.border.withValues(alpha: 0.6)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(23),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 140,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (recentBounds != null && latestRoute != null)
                          RepaintBoundary(
                            child: IgnorePointer(
                              child: FlutterMap(
                                key: ValueKey(latestRoute.clientRunId),
                                options: MapOptions(
                                  initialCameraFit: CameraFit.bounds(
                                    bounds: recentBounds,
                                    padding: const EdgeInsets.all(24),
                                    maxZoom: 16.5,
                                  ),
                                  interactionOptions: const InteractionOptions(
                                    flags: InteractiveFlag.none,
                                  ),
                                ),
                                children: [
                                  _buildTileLayer(brightness),
                                  PolylineLayer(
                                    polylines: [
                                      // Glow halo
                                      for (final seg in data.segments)
                                        Polyline(
                                          points: seg.points,
                                          strokeWidth:
                                              HeatmapPalette.strokeWidthForLevel(
                                                seg.heatLevel,
                                              ) *
                                              2.4,
                                          color: HeatmapPalette.forLevel(
                                            seg.heatLevel,
                                          ).withValues(alpha: 0.28),
                                          strokeCap: StrokeCap.round,
                                          strokeJoin: StrokeJoin.round,
                                        ),
                                      // Core line
                                      for (final seg in data.segments)
                                        Polyline(
                                          points: seg.points,
                                          strokeWidth:
                                              HeatmapPalette.strokeWidthForLevel(
                                                seg.heatLevel,
                                              ),
                                          color: HeatmapPalette.forLevel(
                                            seg.heatLevel,
                                          ).withValues(
                                            alpha:
                                                HeatmapPalette.opacityForLevel(
                                                  seg.heatLevel,
                                                ),
                                          ),
                                          strokeCap: StrokeCap.round,
                                          strokeJoin: StrokeJoin.round,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E1318)
                                  : colors.surfaceRaised,
                            ),
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    PhosphorIcons.mapTrifold,
                                    size: 18,
                                    color: colors.textDisabled,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      state.loading
                                          ? 'Loading routes...'
                                          : 'Record outdoor runs to light up your map',
                                      textAlign: TextAlign.center,
                                      style: AppTextStyles.label(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: colors.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            PhosphorIcons.fireFill,
                            color: colors.accent,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Activity Heat Map',
                                style: AppTextStyles.bodyLargeBold(
                                  color: colors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                data.isEmpty
                                    ? 'Explore your most-used routes'
                                    : '${data.routeCount} $routeText • ${RunFormatUtils.formatDistance(data.totalDistanceM, useMiles)} $unit mapped',
                                style: AppTextStyles.bodyMedium(
                                  color: colors.textSecondary,
                                ).copyWith(fontSize: 12.5),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          PhosphorIcons.caretRight,
                          color: colors.textSecondary,
                          size: 18,
                        ),
                      ],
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
}
