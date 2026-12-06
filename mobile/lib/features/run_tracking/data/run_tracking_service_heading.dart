import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';

import '../domain/run_tracking_entity_heading.dart';
import '../domain/run_tracking_use_case_heading_fusion.dart';

/// Sensor-fusion service combining device compass and GPS course heading.
class RunHeadingService {
  Stream<HeadingData> watchHeading() {
    StreamSubscription<CompassEvent>? compassSub;
    StreamSubscription<Position>? positionSub;

    double? latestCompassHeading;
    double? latestCompassAccuracy;
    double? latestGpsHeading;
    double? latestGpsSpeedMps;
    double? smoothedHeading;
    var active = false;

    late final StreamController<HeadingData> controller;

    void emitFused() {
      if (controller.isClosed) return;
      final fused = HeadingFusion.fuse(
        compassHeading: latestCompassHeading,
        compassAccuracy: latestCompassAccuracy,
        gpsHeading: latestGpsHeading,
        gpsSpeedMps: latestGpsSpeedMps,
      );
      if (fused == null) return;

      smoothedHeading = smoothedHeading == null
          ? fused.headingDegrees
          : HeadingFusion.smoothDegrees(
              smoothedHeading!,
              fused.headingDegrees,
            );

      controller.add(
        HeadingData(
          headingDegrees: smoothedHeading!,
          accuracyDegrees: fused.accuracyDegrees,
          isGpsHeading: fused.isGpsHeading,
        ),
      );
    }

    Future<void> startStreams() async {
      active = true;
      try {
        compassSub = FlutterCompass.events?.listen(
          (event) {
            if (event.heading != null && event.heading!.isFinite) {
              latestCompassHeading = event.heading;
              latestCompassAccuracy = event.accuracy;
              emitFused();
            }
          },
          onError: (Object error) {
            debugPrint('[HEADING] Compass stream error: $error');
          },
        );
      } catch (error) {
        debugPrint('[HEADING] Compass unavailable: $error');
      }

      try {
        final permission = await Geolocator.checkPermission();
        if (!active || controller.isClosed || !controller.hasListener) return;
        if (permission == LocationPermission.always ||
            permission == LocationPermission.whileInUse) {
          positionSub = Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 2,
            ),
          ).listen(
            (position) {
              latestGpsHeading = position.heading;
              latestGpsSpeedMps = position.speed;
              emitFused();
            },
            onError: (Object error) {
              debugPrint('[HEADING] GPS stream error: $error');
            },
          );
        }
      } catch (error) {
        debugPrint('[HEADING] GPS stream unavailable: $error');
      }
    }

    Future<void> stopStreams() async {
      active = false;
      await compassSub?.cancel();
      await positionSub?.cancel();
      compassSub = null;
      positionSub = null;
    }

    controller = StreamController<HeadingData>.broadcast(
      onListen: startStreams,
      onCancel: stopStreams,
    );

    return controller.stream;
  }
}
