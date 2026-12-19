import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import 'package:trailhead_mobile/features/run_tracking/application/run_format_utils.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/presentation/widgets/static_route_map.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/theme/app_text_styles.dart';

import '../../domain/history_entity_share_config.dart';
import '../../state_management/history_bloc_share_activity.dart';

/// Interactive studio canvas preview captured for PNG export on [ShareActivityScreen].
class ShareActivityCanvas extends StatefulWidget {
  const ShareActivityCanvas({
    super.key,
    required this.previewKey,
    required this.run,
    required this.points,
    this.maxElevationM,
    required this.state,
    this.mapTilesLoadedNotifier,
  });

  final GlobalKey previewKey;
  final RunIsar run;
  final List<LatLng> points;
  final double? maxElevationM;
  final ShareActivityState state;
  final ValueNotifier<bool>? mapTilesLoadedNotifier;

  @override
  State<ShareActivityCanvas> createState() => _ShareActivityCanvasState();
}

class _ShareActivityCanvasState extends State<ShareActivityCanvas> {
  final GlobalKey _cardKey = GlobalKey();
  late final ValueNotifier<Alignment> _alignmentNotifier;
  bool _draggingLocally = false;

  @override
  void initState() {
    super.initState();
    _alignmentNotifier = ValueNotifier<Alignment>(widget.state.alignment);
  }

  @override
  void didUpdateWidget(covariant ShareActivityCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_draggingLocally &&
        widget.state.alignment != oldWidget.state.alignment) {
      _alignmentNotifier.value = widget.state.alignment;
    }
  }

  @override
  void dispose() {
    _alignmentNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final useMiles = context.watch<DistanceUnitCubit>().state;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final state = widget.state;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: AspectRatio(
          aspectRatio: state.aspectRatio.ratio,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: colors.border.withValues(alpha: 0.5),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: RepaintBoundary(
                key: widget.previewKey,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (state.backgroundPhoto != null)
                      Image.file(state.backgroundPhoto!, fit: BoxFit.cover)
                    else if (state.useMapBackground && widget.points.isNotEmpty)
                      ExcludeSemantics(
                        child: StaticRouteMap(
                          points: widget.points,
                          showBaseMap: true,
                          showMarkers: true,
                          showKilometerMarkers: false,
                          isSatellite: state.mapTheme == ShareMapTheme.satellite,
                          isMonochrome: state.mapTheme != ShareMapTheme.satellite,
                          brightnessOverride: switch (state.mapTheme) {
                            ShareMapTheme.dark => Brightness.dark,
                            ShareMapTheme.light => Brightness.light,
                            ShareMapTheme.satellite => Brightness.light,
                          },
                          interactive: false,
                          routeColor: state.routeColor,
                          borderRadius: 0,
                          padding: const EdgeInsets.fromLTRB(36, 36, 36, 120),
                          tilesLoadedNotifier: widget.mapTilesLoadedNotifier,
                        ),
                      )
                    else
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              colors.surfaceRaised,
                              colors.background,
                            ],
                          ),
                        ),
                      ),
                    Container(
                      color: Colors.black.withValues(
                        alpha: (state.backgroundPhoto != null ||
                                state.useMapBackground)
                            ? state.dimming
                            : 0.14,
                      ),
                    ),
                    if (state.useMapBackground && widget.points.isNotEmpty)
                      _MapRouteStatsOverlay(
                        run: widget.run,
                        maxElevationM: widget.maxElevationM,
                        state: state,
                        useMiles: useMiles,
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final maxSafeW = math.max<double>(
                            0.0,
                            constraints.maxWidth - 24.0,
                          );
                          final maxSafeH = math.max<double>(
                            0.0,
                            constraints.maxHeight - 24.0,
                          );
                          final targetW = (maxSafeW * state.overlayScale)
                              .clamp(math.min(160.0, maxSafeW), maxSafeW)
                              .toDouble();
                          final bloc = context.read<ShareActivityBloc>();

                          final overlayCard = ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: targetW,
                              maxHeight: maxSafeH,
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _ShareOverlayCard(
                                key: _cardKey,
                                run: widget.run,
                                points: widget.points,
                                maxElevationM: widget.maxElevationM,
                                state: state,
                                useMiles: useMiles,
                                cardWidth: math.max(160.0, targetW),
                              ),
                            ),
                          );

                          return Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: ValueListenableBuilder<Alignment>(
                              valueListenable: _alignmentNotifier,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onPanStart: (_) {
                                  _draggingLocally = true;
                                  context.read<HapticsCubit>().lightImpact();
                                },
                                onPanUpdate: (details) {
                                  final cardBox =
                                      _cardKey.currentContext?.findRenderObject()
                                          as RenderBox?;
                                  final cardSize = cardBox?.size;
                                  final slackW = math.max(
                                    0.0,
                                    maxSafeW - (cardSize?.width ?? targetW),
                                  );
                                  final slackH = math.max(
                                    0.0,
                                    maxSafeH -
                                        (cardSize?.height ?? maxSafeH * 0.45),
                                  );
                                  final dx = slackW > 1.0
                                      ? details.delta.dx / (slackW / 2)
                                      : 0.0;
                                  final dy = slackH > 1.0
                                      ? details.delta.dy / (slackH / 2)
                                      : 0.0;
                                  final current = _alignmentNotifier.value;
                                  _alignmentNotifier.value = Alignment(
                                    (current.x + dx).clamp(-1.0, 1.0),
                                    (current.y + dy).clamp(-1.0, 1.0),
                                  );
                                },
                                onPanEnd: (_) {
                                  _draggingLocally = false;
                                  bloc.add(
                                    ShareAlignmentSelected(
                                      _alignmentNotifier.value,
                                    ),
                                  );
                                },
                                onPanCancel: () {
                                  _draggingLocally = false;
                                  bloc.add(
                                    ShareAlignmentSelected(
                                      _alignmentNotifier.value,
                                    ),
                                  );
                                },
                                child: overlayCard,
                              ),
                              builder: (context, alignment, child) =>
                                  AnimatedAlign(
                                    duration: (_draggingLocally || reduceMotion)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 220),
                                    curve: Curves.easeOutCubic,
                                    alignment: alignment,
                                    child: child,
                                  ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ShareOverlayCard extends StatelessWidget {
  const _ShareOverlayCard({
    super.key,
    required this.run,
    required this.points,
    this.maxElevationM,
    required this.state,
    required this.useMiles,
    required this.cardWidth,
  });

  final RunIsar run;
  final List<LatLng> points;
  final double? maxElevationM;
  final ShareActivityState state;
  final bool useMiles;
  final double cardWidth;

  @override
  Widget build(BuildContext context) {
    final scale = state.overlayScale;
    final distanceStr = RunFormatUtils.formatDistance(
      run.distanceM ?? 0,
      useMiles,
    );
    final unitStr = RunFormatUtils.getUnitStringUpper(useMiles);
    final durationStr = RunFormatUtils.formatDuration(run.durationS ?? 0);
    final paceStr = RunFormatUtils.formatPace(
      run.distanceM ?? 0,
      run.durationS ?? 0,
      useMiles,
    );
    final hasMaxElev = maxElevationM != null;
    final elevValue = maxElevationM ?? run.elevationGainM ?? 0;
    final elevLabel = hasMaxElev ? 'MAX ELEV' : 'ELEV GAIN';
    final elevStr = '${elevValue.toStringAsFixed(0)} m';

    final useDarkInk = switch (state.backgroundPhoto) {
      final _? when state.photoLuminance != null =>
        state.photoLuminance! * (1.0 - state.dimming) > 0.55,
      null => Theme.of(context).brightness == Brightness.light,
      _ => false,
    };
    final adaptivePrimary =
        useDarkInk ? const Color(0xFF141416) : Colors.white;
    final adaptiveSecondary = useDarkInk
        ? const Color(0xFF141416).withValues(alpha: 0.76)
        : Colors.white.withValues(alpha: 0.88);
    final List<Shadow>? adaptiveShadow = useDarkInk
        ? null
        : const [
            Shadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 1)),
          ];

    if (state.routeOnly) {
      final hasRoute = points.length >= 2;
      if (!hasRoute && !state.showRouteOnlyStats) {
        return const SizedBox.shrink();
      }
      final routeSize = hasRoute
          ? _computeRouteBoxSize(
              points,
              maxExtent: (cardWidth * 0.62).clamp(88.0, 210.0),
            )
          : Size.zero;
      if (!state.showRouteOnlyStats) {
        return SizedBox(
          width: routeSize.width,
          height: routeSize.height,
          child: CustomPaint(
            size: Size.infinite,
            painter: _RoutePolylinePainter(
              points: points,
              routeColor: state.routeColor,
            ),
          ),
        );
      }

      final boxWidth = math.max(routeSize.width, 190.0 * scale).clamp(150.0, cardWidth);
      return SizedBox(
        width: boxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasRoute) ...[
              SizedBox(
                width: routeSize.width,
                height: routeSize.height,
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _RoutePolylinePainter(
                    points: points,
                    routeColor: state.routeColor,
                  ),
                ),
              ),
              SizedBox(height: 6.0 * scale),
              Container(
                width: 24,
                height: 2,
                decoration: BoxDecoration(
                  color: state.routeColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              SizedBox(height: 6.0 * scale),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  distanceStr,
                  style: AppTextStyles.displayMedium(color: adaptivePrimary)
                      .copyWith(
                    fontSize: (30.0 * scale).clamp(22.0, 34.0),
                    height: 0.95,
                    shadows: adaptiveShadow,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  unitStr,
                  style: AppTextStyles.retroLabel(
                    color: state.routeColor,
                  ).copyWith(
                    fontSize: (10.5 * scale).clamp(8.5, 11.5),
                    shadows: adaptiveShadow,
                  ),
                ),
              ],
            ),
            SizedBox(height: 6.0 * scale),
            if (state.showRouteOnlyStatIcons)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildRouteOnlyStatItem(
                    icon: PhosphorIcons.timer,
                    value: durationStr,
                    scale: scale,
                    accentColor: state.routeColor,
                    textColor: adaptiveSecondary,
                    shadows: adaptiveShadow,
                  ),
                  _buildRouteOnlyStatItem(
                    icon: PhosphorIcons.lightning,
                    value: '$paceStr /${unitStr.toLowerCase()}',
                    scale: scale,
                    accentColor: state.routeColor,
                    textColor: adaptiveSecondary,
                    shadows: adaptiveShadow,
                  ),
                  _buildRouteOnlyStatItem(
                    icon: PhosphorIcons.mountains,
                    value: elevStr,
                    scale: scale,
                    accentColor: state.routeColor,
                    textColor: adaptiveSecondary,
                    shadows: adaptiveShadow,
                  ),
                ],
              )
            else
              Text(
                '$durationStr  ·  $paceStr /${unitStr.toLowerCase()}  ·  $elevStr',
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.label(
                  color: adaptiveSecondary,
                ).copyWith(
                  fontSize: (10.5 * scale).clamp(8.5, 11.5),
                  shadows: adaptiveShadow,
                ),
              ),
          ],
        ),
      );
    }

    final activityType = (run.activityType ?? 'run').toUpperCase();

    final paddingVal = (12.0 * scale).clamp(8.0, 16.0);
    final routeH = (75.0 * scale).clamp(40.0, 95.0);

    final isLightCard = state.cardBackground == ShareCardBackground.light;
    final isClearCard = state.cardBackground == ShareCardBackground.none;
    final primaryTextColor = isClearCard
        ? adaptivePrimary
        : (isLightCard ? const Color(0xFF121212) : Colors.white);
    final secondaryTextColor = isClearCard
        ? adaptiveSecondary
        : (isLightCard
            ? const Color(0xFF121212).withValues(alpha: 0.65)
            : Colors.white.withValues(alpha: 0.65));

    final BoxDecoration? cardDecoration = switch (state.cardBackground) {
      ShareCardBackground.dark => BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.18),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      ShareCardBackground.light => BoxDecoration(
        color: Colors.white.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.black.withValues(alpha: 0.08),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      ShareCardBackground.none => null,
    };

    return Container(
      width: cardWidth,
      padding: EdgeInsets.all(paddingVal),
      decoration: cardDecoration,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 6,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: state.routeColor.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: state.routeColor.withValues(alpha: 0.6),
                    width: 1,
                  ),
                ),
                child: Text(
                  activityType,
                  style: AppTextStyles.labelCaps(color: state.routeColor)
                      .copyWith(fontSize: (10.0 * scale).clamp(8.0, 11.0)),
                ),
              ),
              Text(
                'TRAILHEAD',
                style: AppTextStyles.retroLabel(
                  color: secondaryTextColor,
                ).copyWith(fontSize: (10.0 * scale).clamp(8.0, 11.0)),
              ),
            ],
          ),
          if (state.showRoute && points.length >= 2) ...[
            SizedBox(height: 8.0 * scale),
            SizedBox(
              height: routeH,
              child: CustomPaint(
                size: Size.infinite,
                painter: _RoutePolylinePainter(
                  points: points,
                  routeColor: state.routeColor,
                ),
              ),
            ),
          ],
          SizedBox(height: 8.0 * scale),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  distanceStr,
                  style: AppTextStyles.displayLarge(color: primaryTextColor)
                      .copyWith(
                        fontSize: (44.0 * scale).clamp(28.0, 48.0),
                        height: 0.95,
                      ),
                ),
                const SizedBox(width: 5),
                Text(
                  unitStr,
                  style: AppTextStyles.retroLabel(
                    color: secondaryTextColor,
                  ).copyWith(fontSize: (11.0 * scale).clamp(9.0, 12.0)),
                ),
              ],
            ),
          ),
          SizedBox(height: 8.0 * scale),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: _buildMiniStat(
                  'TIME',
                  durationStr,
                  scale,
                  primaryTextColor,
                  secondaryTextColor,
                ),
              ),
              Flexible(
                child: _buildMiniStat(
                  'PACE',
                  '$paceStr /${unitStr.toLowerCase()}',
                  scale,
                  primaryTextColor,
                  secondaryTextColor,
                ),
              ),
              Flexible(
                child: _buildMiniStat(
                  elevLabel,
                  elevStr,
                  scale,
                  primaryTextColor,
                  secondaryTextColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRouteOnlyStatItem({
    required IconData icon,
    required String value,
    required double scale,
    required Color accentColor,
    required Color textColor,
    List<Shadow>? shadows,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: (12.0 * scale).clamp(10.0, 14.0),
          color: accentColor,
          shadows: shadows,
        ),
        SizedBox(height: 2.0 * scale),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.label(
            color: textColor,
          ).copyWith(
            fontSize: (10.5 * scale).clamp(8.5, 11.5),
            shadows: shadows,
          ),
        ),
      ],
    );
  }

  static Size _computeRouteBoxSize(
    List<LatLng> points, {
    required double maxExtent,
  }) {
    double minLat = 90.0, maxLat = -90.0, minLng = 180.0, maxLng = -180.0;
    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }
    final latRange = maxLat - minLat;
    final lngRange = maxLng - minLng;
    if (latRange <= 0 || lngRange <= 0) {
      return Size(maxExtent, maxExtent);
    }
    final aspect = (lngRange / latRange).clamp(0.4, 2.2);
    if (aspect >= 1.0) {
      return Size(maxExtent, (maxExtent / aspect).clamp(64.0, maxExtent));
    }
    return Size((maxExtent * aspect).clamp(64.0, maxExtent), maxExtent);
  }

  Widget _buildMiniStat(
    String label,
    String value,
    double scale,
    Color primaryColor,
    Color secondaryColor,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AppTextStyles.displayMedium(color: primaryColor).copyWith(
            fontSize: (18.0 * scale).clamp(13.0, 20.0),
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          label,
          style: AppTextStyles.labelCaps(
            color: secondaryColor,
          ).copyWith(fontSize: (8.5 * scale).clamp(7.0, 10.0)),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _RoutePolylinePainter extends CustomPainter {
  const _RoutePolylinePainter({required this.points, required this.routeColor});

  final List<LatLng> points;
  final Color routeColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;

    double minLat = 90.0, maxLat = -90.0, minLng = 180.0, maxLng = -180.0;
    for (final p in points) {
      if (p.latitude < minLat) minLat = p.latitude;
      if (p.latitude > maxLat) maxLat = p.latitude;
      if (p.longitude < minLng) minLng = p.longitude;
      if (p.longitude > maxLng) maxLng = p.longitude;
    }

    final latRange = maxLat - minLat;
    final lngRange = maxLng - minLng;
    if (latRange <= 0 && lngRange <= 0) return;

    const padding = 10.0;
    final drawableWidth = size.width - (padding * 2);
    final drawableHeight = size.height - (padding * 2);

    final double scale;
    if (lngRange <= 0) {
      scale = drawableHeight / latRange;
    } else if (latRange <= 0) {
      scale = drawableWidth / lngRange;
    } else {
      scale = math.min(drawableWidth / lngRange, drawableHeight / latRange);
    }

    final offsetX = (size.width - (lngRange * scale)) / 2;
    final offsetY = (size.height - (latRange * scale)) / 2;

    final path = ui.Path();
    var first = true;
    for (final p in points) {
      final x = offsetX + (p.longitude - minLng) * scale;
      final y = offsetY + (maxLat - p.latitude) * scale;
      if (first) {
        path.moveTo(x, y);
        first = false;
      } else {
        path.lineTo(x, y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.5)
        ..strokeWidth = 6.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.drawPath(
      path,
      Paint()
        ..color = routeColor
        ..strokeWidth = 4.0
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RoutePolylinePainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.routeColor != routeColor;
}

class _MapRouteStatsOverlay extends StatelessWidget {
  const _MapRouteStatsOverlay({
    required this.run,
    this.maxElevationM,
    required this.state,
    required this.useMiles,
  });

  final RunIsar run;
  final double? maxElevationM;
  final ShareActivityState state;
  final bool useMiles;

  @override
  Widget build(BuildContext context) {
    final distanceStr = RunFormatUtils.formatDistance(
      run.distanceM ?? 0,
      useMiles,
    );
    final unitStr = RunFormatUtils.getUnitStringUpper(useMiles);
    final durationStr = RunFormatUtils.formatDuration(run.durationS ?? 0);
    final paceStr = RunFormatUtils.formatPace(
      run.distanceM ?? 0,
      run.durationS ?? 0,
      useMiles,
    );
    final hasMaxElev = maxElevationM != null;
    final elevValue = maxElevationM ?? run.elevationGainM ?? 0;
    final elevLabel = hasMaxElev ? 'MAX ELEV' : 'ELEV GAIN';
    final elevStr = '${elevValue.toStringAsFixed(0)} m';

    final title = RunFormatUtils.getRunTitle(
      run.title,
      run.startTime,
      activityType: run.activityType ?? 'run',
      distanceM: run.distanceM,
      subjectiveEffort: run.subjectiveEffort,
      conditions: run.conditions,
    );

    final isTransparent = state.cardBackground == ShareCardBackground.none;
    final isLight = state.cardBackground == ShareCardBackground.light;
    final panelColor = switch (state.cardBackground) {
      ShareCardBackground.dark => const Color(0xFF141416).withValues(alpha: 0.88),
      ShareCardBackground.light => Colors.white.withValues(alpha: 0.92),
      ShareCardBackground.none => Colors.transparent,
    };
    final borderColor = switch (state.cardBackground) {
      ShareCardBackground.dark => Colors.white.withValues(alpha: 0.14),
      ShareCardBackground.light => Colors.black.withValues(alpha: 0.10),
      ShareCardBackground.none => Colors.transparent,
    };
    final primaryText = isLight ? const Color(0xFF141416) : Colors.white;
    final secondaryText = isLight
        ? const Color(0xFF141416).withValues(alpha: 0.68)
        : Colors.white.withValues(alpha: isTransparent ? 0.90 : 0.72);

    return Stack(
      fit: StackFit.expand,
      children: [
        if (isTransparent)
          Align(
            alignment: Alignment.bottomCenter,
            child: IgnorePointer(
              child: Container(
                height: 130,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.72),
                      Colors.black.withValues(alpha: 0.36),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.55, 1.0],
                  ),
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top floating map header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'TRAILHEAD',
                    style: AppTextStyles.retroLabel(
                      color: state.routeColor,
                    ).copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.8,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isTransparent
                            ? Colors.black.withValues(alpha: 0.62)
                            : panelColor,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: isTransparent
                              ? Colors.white.withValues(alpha: 0.22)
                              : borderColor,
                        ),
                      ),
                      child: Text(
                        title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelCaps(
                          color: isTransparent ? Colors.white : primaryText,
                        ).copyWith(fontSize: 10),
                      ),
                    ),
                  ),
                ],
              ),

              // Bottom map telemetry dock
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: panelColor,
                  borderRadius: BorderRadius.circular(18),
                  border: isTransparent ? null : Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              distanceStr,
                              style: AppTextStyles.displayLarge(
                                color: primaryText,
                              ).copyWith(
                                fontSize: 36,
                                height: 1.0,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              unitStr,
                              style: AppTextStyles.labelCaps(
                                color: state.routeColor,
                              ).copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'DISTANCE',
                          style: AppTextStyles.label(
                            color: secondaryText,
                          ).copyWith(
                            fontSize: 9,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      width: 1,
                      height: 36,
                      margin: const EdgeInsets.symmetric(horizontal: 14),
                      color: isTransparent
                          ? Colors.white.withValues(alpha: 0.35)
                          : borderColor,
                    ),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _mapStatCol(
                            label: 'PACE',
                            value: paceStr,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                          ),
                          _mapStatCol(
                            label: 'TIME',
                            value: durationStr,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                          ),
                          _mapStatCol(
                            label: elevLabel,
                            value: elevStr,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _mapStatCol({
    required String label,
    required String value,
    required Color primaryText,
    required Color secondaryText,
  }) {
    return Flexible(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: AppTextStyles.title(
                color: primaryText,
              ).copyWith(
                fontSize: 15,
                fontWeight: FontWeight.bold,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.label(
              color: secondaryText,
            ).copyWith(fontSize: 9, letterSpacing: 0.8),
          ),
        ],
      ),
    );
  }
}
