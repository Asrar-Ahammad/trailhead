import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/navigation/presentation/navigation_widget_genie_route.dart';

void main() {
  const surfaceSize = Size(400, 800);
  const targetRect = Rect.fromLTWH(316, 704, 60, 60);

  group('computeGenieRowSlice', () {
    test('closeProgress=0 matches full screen bounds for all rows', () {
      for (final u in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        final slice = computeGenieRowSlice(
          surfaceSize: surfaceSize,
          targetRect: targetRect,
          u: u,
          closeProgress: 0.0,
        );
        expect(slice.left, closeTo(0.0, 1e-6));
        expect(slice.right, closeTo(surfaceSize.width, 1e-6));
        expect(slice.y, closeTo(u * surfaceSize.height, 1e-6));
      }
    });

    test('closeProgress=1 converges to a point at FAB center', () {
      for (final u in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        final slice = computeGenieRowSlice(
          surfaceSize: surfaceSize,
          targetRect: targetRect,
          u: u,
          closeProgress: 1.0,
        );
        expect(slice.left, closeTo(targetRect.center.dx, 1e-6));
        expect(slice.right, closeTo(targetRect.center.dx, 1e-6));
        expect(slice.width, closeTo(0.0, 1e-6));
        expect(slice.y, closeTo(targetRect.center.dy, 1e-6));
      }
    });

    test('mid-progress pinches bottom edge narrower than top edge', () {
      for (final p in [0.35, 0.5, 0.65]) {
        final top = computeGenieRowSlice(
          surfaceSize: surfaceSize,
          targetRect: targetRect,
          u: 0.0,
          closeProgress: p,
        );
        final bottom = computeGenieRowSlice(
          surfaceSize: surfaceSize,
          targetRect: targetRect,
          u: 1.0,
          closeProgress: p,
        );
        expect(
          bottom.width,
          lessThan(top.width),
          reason: 'At p=$p, bottom (${bottom.width}) should be narrower than top (${top.width})',
        );
        expect(bottom.left, greaterThan(top.left));
        expect(bottom.y, greaterThanOrEqualTo(top.y));
      }
    });

    test('vertical height squeezes monotonically as closeProgress increases', () {
      double? prevHeight;
      for (var step = 0; step <= 20; step++) {
        final p = step / 20.0;
        final top = computeGenieRowSlice(
          surfaceSize: surfaceSize,
          targetRect: targetRect,
          u: 0.0,
          closeProgress: p,
        );
        final bottom = computeGenieRowSlice(
          surfaceSize: surfaceSize,
          targetRect: targetRect,
          u: 1.0,
          closeProgress: p,
        );
        final height = bottom.y - top.y;
        expect(height, greaterThanOrEqualTo(-1e-6));
        if (prevHeight != null) {
          expect(
            height,
            lessThanOrEqualTo(prevHeight + 1e-6),
            reason: 'Height should not grow from step ${step - 1} to $step',
          );
        }
        prevHeight = height;
      }
    });
  });

  group('genie helpers', () {
    test('buildGenieFunnelPath produces a non-empty bounded path', () {
      final path = buildGenieFunnelPath(
        surfaceSize: surfaceSize,
        targetRect: targetRect,
        closeProgress: 0.5,
      );
      final bounds = path.getBounds();
      expect(bounds.isEmpty, isFalse);
      expect(bounds.bottom, lessThanOrEqualTo(surfaceSize.height + 1e-4));
      expect(bounds.left, greaterThanOrEqualTo(-1e-4));
      expect(bounds.right, lessThanOrEqualTo(surfaceSize.width + 1e-4));
    });

    test('computeGenieOpacity holds opaque until tail fade then hits 0', () {
      expect(computeGenieOpacity(0.0), 1.0);
      expect(computeGenieOpacity(0.5), 1.0);
      expect(computeGenieOpacity(0.78), 1.0);
      expect(computeGenieOpacity(0.9), inInclusiveRange(0.0, 1.0));
      expect(computeGenieOpacity(1.0), closeTo(0.0, 1e-6));
    });
  });

  group('GenieRouteTransition', () {
    testWidgets('renders child cleanly at open and mid-transition', (tester) async {
      final controller = AnimationController(
        vsync: tester,
        value: 1.0,
        duration: const Duration(milliseconds: 400),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GenieRouteTransition(
              animation: controller,
              targetRect: targetRect,
              child: const Center(child: Text('Chat Coach')),
            ),
          ),
        ),
      );

      expect(find.text('Chat Coach'), findsOneWidget);
      expect(find.byType(ClipPath), findsNothing);

      controller.value = 0.5;
      await tester.pump();

      expect(find.text('Chat Coach'), findsOneWidget);
      // Either the pixel-warped mesh painter (when snapshot succeeded) or the
      // ClipPath funnel fallback must be active mid-transition.
      final hasMeshOrClip =
          find.byType(CustomPaint).evaluate().isNotEmpty ||
          find.byType(ClipPath).evaluate().isNotEmpty;
      expect(hasMeshOrClip, isTrue);
    });

    testWidgets('falls back to ClipPath when no snapshot is captured yet', (tester) async {
      final controller = AnimationController(
        vsync: tester,
        value: 0.5,
        duration: const Duration(milliseconds: 400),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GenieRouteTransition(
              animation: controller,
              targetRect: targetRect,
              child: const Center(child: Text('Chat Coach')),
            ),
          ),
        ),
      );

      expect(find.text('Chat Coach'), findsOneWidget);
      expect(find.byType(ClipPath), findsOneWidget);
    });

    testWidgets('reducedMotion renders child directly without genie warp', (tester) async {
      final controller = AnimationController(
        vsync: tester,
        value: 0.5,
        duration: const Duration(milliseconds: 400),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GenieRouteTransition(
              animation: controller,
              targetRect: targetRect,
              reducedMotion: true,
              child: const Center(child: Text('Chat Coach')),
            ),
          ),
        ),
      );

      expect(find.text('Chat Coach'), findsOneWidget);
      expect(find.byType(ClipPath), findsNothing);
    });
  });
}
