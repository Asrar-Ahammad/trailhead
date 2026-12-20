import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/home_widget_fade_in.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/home_widget_tactile_press.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/home_widget_weekly_summary.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/widgets/dashboard_loading_label.dart';

void main() {
  testWidgets(
    'Reduced motion cancels a delayed entrance without replacing the child',
    (tester) async {
      Widget build(bool reduced) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: const HomeFadeIn(delayMs: 175, child: Text('Ready')),
        ),
      );
      await tester.pumpWidget(build(false));
      final original = tester.element(find.text('Ready'));
      await tester.pumpWidget(build(true));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpWidget(build(false));
      expect(tester.element(find.text('Ready')), same(original));
      expect(
        tester
            .widget<FadeTransition>(find.byType(FadeTransition))
            .opacity
            .value,
        1,
      );
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets('Cancelled presses settle and reduced motion still allows taps', (
    tester,
  ) async {
    int taps = 0;
    Widget build(bool reduced) => Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Center(
          child: HomeTactilePress(
            onTap: () => taps++,
            child: const SizedBox.square(dimension: 64),
          ),
        ),
      ),
    );
    double scale() => tester
        .widget<ScaleTransition>(find.byType(ScaleTransition))
        .scale
        .value;
    await tester.pumpWidget(build(false));
    final press = find.byType(HomeTactilePress);
    final gesture = await tester.startGesture(tester.getCenter(press));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 100));
    expect(scale(), lessThan(1));
    await gesture.cancel();
    await tester.pumpAndSettle();
    expect(scale(), 1);
    expect(taps, 0);
    await tester.pumpWidget(build(true));
    await tester.tap(press);
    await tester.pump();
    expect(taps, 1);
    expect(scale(), 1);
  });

  for (final dark in [false, true]) {
    testWidgets('Weekly values and units on ${dark ? "dark" : "light"} Home', (
      tester,
    ) async {
      final colors = dark ? AppColors.dark : AppColors.light;
      Widget build(double km, {bool reduced = false, bool miles = false}) =>
          MaterialApp(
            theme: ThemeData(
              brightness: dark ? Brightness.dark : Brightness.light,
              extensions: [colors],
            ),
            home: MediaQuery(
              data: MediaQueryData(
                disableAnimations: reduced,
                textScaler: TextScaler.linear(2),
              ),
              child: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 264,
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          HomeWeeklySummary(
                            colors: colors,
                            useMiles: miles,
                            summary: (
                              runCount: 1,
                              streakDays: 1,
                              streakAtRisk: true,
                              distanceKm: km,
                              chartData: [km, 0, 0, 0, 0, 0, 0],
                            ),
                          ),
                          const DashboardLoadingLabel(
                            text: 'ANALYZING WEATHER PACING',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
      await tester.pumpWidget(build(10));
      await tester.pumpAndSettle();
      expect(find.text('10.0'), findsOneWidget);
      await tester.pumpWidget(build(20));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('20.0'), findsNothing);
      await tester.pumpWidget(build(20, miles: true));
      expect(find.text('12.4'), findsOneWidget);
      await tester.pumpWidget(build(30, reduced: true));
      expect(find.text('30.0'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
