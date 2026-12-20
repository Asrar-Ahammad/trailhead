import 'dart:async';
import 'package:trailhead_mobile/features/home/data/home_repository_implementation_dashboard.dart';
import 'package:trailhead_mobile/features/weather/domain/weather_repository_current_conditions.dart';
import 'support/home_fixtures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/chat/presentation/chat_screen_coach_conversation.dart';
import 'package:trailhead_mobile/features/history/presentation/run_detail_screen.dart';
import 'package:trailhead_mobile/features/home/presentation/home_screen.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/home_widget_header.dart';
import 'package:trailhead_mobile/features/navigation/domain/navigation_entity_main_tab.dart';
import 'package:trailhead_mobile/shared/state_management/global/navigation_cubit_main_tab.dart';
import 'support/home_harness.dart';

class _Routes extends NavigatorObserver {
  MaterialPageRoute<dynamic>? last;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is MaterialPageRoute && previousRoute != null) last = route;
  }
}

class _RecoveringDashboard extends LayoutHomeRepository {
  final updates = StreamController<HomeWeeklyData>();
  @override
  Stream<HomeWeeklyData> watchWeek() => updates.stream;
}

class _UnavailableWeather extends LayoutWeatherRepository {
  @override
  Future<WeatherConditions> getCurrentWeather() async =>
      throw StateError('offline');
}

void main() {
  testWidgets(
    'Home recovers from a weekly data error without Coach or weather',
    (tester) async {
      final repo = _RecoveringDashboard();
      addTearDown(repo.updates.close);
      await tester.pumpWidget(
        homeHarness(repo, weather: _UnavailableWeather()),
      );
      await tester.pumpAndSettle();
      expect(find.text('FETCHING RUNS'), findsOneWidget);
      repo.updates.addError(StateError('offline'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Could not load dashboard'), findsOneWidget);
      repo.updates.add((
        summary: (
          distanceKm: 0.0,
          runCount: 0,
          chartData: List.filled(7, 0.0),
          streakDays: 0,
          streakAtRisk: false,
        ),
        mostRecentRun: null,
      ));
      await tester.pumpAndSettle();
      expect(find.text('NO RUNS THIS WEEK'), findsOneWidget);
      expect(find.text('LAST ACTIVITY'), findsNothing);
      expect(find.byTooltip('Ask Coach'), findsNothing);
      expect(find.textContaining('Weather pacing requires'), findsOneWidget);
      expect(find.text('GOALS'), findsOneWidget);
      final start = find.text('START RUN / WALK');
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(
        tester.element(find.byType(HomeScreen)).read<NavigationCubit>().state,
        MainTab.record,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final layout in [
    (size: const Size(320, 568), dark: true, scale: 2.0, miles: false),
    (size: const Size(390, 844), dark: false, scale: 1.0, miles: false),
    (size: const Size(844, 390), dark: true, scale: 1.3, miles: true),
    (size: const Size(1024, 768), dark: false, scale: 1.0, miles: true),
  ]) {
    testWidgets('Home scrolls without reloading at ${layout.size}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(layout.size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repo = DashboardFixture();
      await tester.pumpWidget(
        homeHarness(
          repo,
          dark: layout.dark,
          scale: layout.scale,
          miles: layout.miles,
          reduced: layout.scale == 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final header = find.byType(HomeHeader);
      final bounds = tester.getRect(header);
      expect(bounds.width, lessThanOrEqualTo(680));
      final city = tester.getRect(find.text('LOCAL'));
      expect(
        city.right,
        closeTo(bounds.right - (bounds.width < 360 ? 16 : 24), 0.1),
      );
      expect(find.text(layout.miles ? '14.9' : '24.0'), findsOneWidget);
      final scroll = find.byType(SingleChildScrollView).first;
      final position = tester
          .state<ScrollableState>(
            find
                .descendant(of: scroll, matching: find.byType(Scrollable))
                .first,
          )
          .position;
      for (var i = 0; i < 3; i++) {
        await tester.fling(scroll, const Offset(0, -240), 2500);
        await tester.pumpAndSettle();
        expect(position.pixels, greaterThan(0));
        await tester.ensureVisible(find.text('LAST ACTIVITY'));
        await tester.pumpAndSettle();
        expect(find.text('LAST ACTIVITY').hitTestable(), findsOneWidget);
        expect(tester.getRect(header), bounds);
        await tester.fling(scroll, const Offset(0, 240), 2500);
        await tester.pumpAndSettle();
      }
      expect(repo.subscriptions, 1);
      expect(repo.coachLoads, 1);
      expect(tester.hasRunningAnimations, isFalse);
      final start = find.text('START RUN / WALK');
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(
        tester.element(find.byType(HomeScreen)).read<NavigationCubit>().state,
        MainTab.record,
      );
      expect(tester.takeException(), isNull);
    });
  }

  for (final coach in [true, false]) {
    final label = coach ? 'Ask Coach' : 'LAST ACTIVITY';
    testWidgets('Home opens the correct destination for $label', (
      tester,
    ) async {
      final repo = DashboardFixture();
      final routes = _Routes();
      await tester.pumpWidget(homeHarness(repo, observers: [routes]));
      await tester.pumpAndSettle();
      final action = coach ? find.byTooltip(label) : find.text(label);
      await tester.ensureVisible(action);
      await tester.pumpAndSettle();
      await tester.tap(action);
      // Inspect the destination without starting chat or activity services.
      final page = routes.last!.builder(tester.element(action));
      if (coach) {
        expect(page, isA<ChatScreen>());
      } else {
        expect((page as RunDetailScreen).run, same(repo.activity));
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
