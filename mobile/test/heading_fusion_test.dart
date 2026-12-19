import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_entity_heading.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_repository_heading.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/run_tracking_use_case_heading_fusion.dart';
import 'package:trailhead_mobile/features/run_tracking/state_management/run_tracking_bloc_heading.dart';

class _FakeHeadingRepository implements RunHeadingRepository {
  final controller = StreamController<HeadingData>.broadcast();

  @override
  Stream<HeadingData> watchHeading() => controller.stream;
}

void main() {
  group('HeadingFusion', () {
    test('uses GPS heading when speed > 1.5 m/s', () {
      final result = HeadingFusion.fuse(
        compassHeading: 45,
        compassAccuracy: 12,
        gpsHeading: 190,
        gpsSpeedMps: 2.0,
      );

      expect(result, isNotNull);
      expect(result!.isGpsHeading, isTrue);
      expect(result.headingDegrees, 190);
      expect(result.accuracyDegrees, isNull);
    });

    test('falls back to compass heading when speed <= 1.5 m/s', () {
      final result = HeadingFusion.fuse(
        compassHeading: 275,
        compassAccuracy: 15,
        gpsHeading: 90,
        gpsSpeedMps: 1.5,
      );

      expect(result, isNotNull);
      expect(result!.isGpsHeading, isFalse);
      expect(result.headingDegrees, 275);
      expect(result.accuracyDegrees, 15);
    });

    test('smooths across 359° to 1° wrap-around along shortest arc', () {
      final smoothed = HeadingFusion.smoothDegrees(359, 1, alpha: 0.5);
      expect(smoothed, closeTo(0.0, 0.001));

      final reverse = HeadingFusion.smoothDegrees(1, 359, alpha: 0.5);
      expect(reverse, closeTo(0.0, 0.001));
    });

    test('widens cone when compass accuracy is low', () {
      final highAcc = HeadingFusion.coneHalfAngleRadians(accuracyDegrees: 5);
      final lowAcc = HeadingFusion.coneHalfAngleRadians(accuracyDegrees: 45);
      expect(lowAcc, greaterThan(highAcc));
    });
  });

  group('HeadingBloc', () {
    test('immediate disposal cannot leave a queued heading subscription', () async {
      final repo = _FakeHeadingRepository();
      final bloc = HeadingBloc(repo)..add(const StartHeadingTracking());
      await bloc.close();
      expect(repo.controller.hasListener, isFalse);
      await repo.controller.close();
    });

    test('computes pointerRotation relative to map camera bearing and cancels on close', () async {
      final repo = _FakeHeadingRepository();
      final bloc = HeadingBloc(repo)..add(const StartHeadingTracking());
      await Future<void>.delayed(Duration.zero);

      repo.controller.add(
        const HeadingData(headingDegrees: 30, accuracyDegrees: 10),
      );
      await Future<void>.delayed(Duration.zero);
      expect(bloc.state.hasHeading, isTrue);
      expect(bloc.state.pointerRotationDegrees, 30);

      bloc.add(const MapCameraBearingChanged(45));
      await Future<void>.delayed(Duration.zero);
      // 30 - 45 = -15 -> normalized to 345
      expect(bloc.state.pointerRotationDegrees, 345);

      bloc.add(const StopHeadingTracking());
      await Future<void>.delayed(Duration.zero);
      expect(repo.controller.hasListener, isFalse);
      bloc.add(const StartHeadingTracking());
      await Future<void>.delayed(Duration.zero);
      expect(repo.controller.hasListener, isTrue);
      expect(bloc.state.mapCameraBearingDegrees, 45);

      await bloc.close();
      expect(repo.controller.hasListener, isFalse);
      await repo.controller.close();
    });
  });
}
