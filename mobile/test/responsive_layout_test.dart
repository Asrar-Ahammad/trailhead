import 'package:trailhead_mobile/features/weather/presentation/weather_pace_card.dart';
import 'package:trailhead_mobile/features/weather/state_management/weather_bloc_pacing.dart';
import 'package:trailhead_mobile/shared/state_management/global/run_tracking_cubit_live_session.dart'
    show RunTrackerCubit;
import 'package:trailhead_mobile/features/haptics/domain/haptics_repository_feedback.dart';
import 'package:trailhead_mobile/features/haptics/domain/haptics_use_case_play_feedback.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/home_widget_distance_chart.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/home_widget_coach_card.dart';
import 'package:trailhead_mobile/features/stats/domain/stats_repository_personal_records.dart';
import 'package:trailhead_mobile/features/stats/state_management/stats_bloc_edit_record.dart';
import 'package:trailhead_mobile/features/you/presentation/widgets/records_tab.dart';
import 'package:trailhead_mobile/features/you/state_management/you_bloc_activity_actions.dart';
import 'package:trailhead_mobile/shared/state_management/global/stats_cubit_records.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/home_widget_weather_details.dart';
import 'package:trailhead_mobile/features/weather/domain/weather_repository_current_conditions.dart';
import 'package:trailhead_mobile/features/weather/domain/weather_use_case_pacing.dart';
import 'package:trailhead_mobile/features/history/presentation/share_activity_screen.dart';
import 'package:trailhead_mobile/features/history/presentation/widgets/history_primary_metric.dart';
import 'package:trailhead_mobile/features/history/presentation/widgets/run_charts_section.dart';
import 'package:trailhead_mobile/features/history/presentation/widgets/run_metric_chart.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_point_isar.dart';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:trailhead_mobile/features/navigation/domain/navigation_entity_main_tab.dart';
import 'package:trailhead_mobile/features/navigation/presentation/navigation_widget_bottom_bar.dart';
import 'package:trailhead_mobile/features/navigation/presentation/navigation_widget_main_tab_bar.dart';
import 'package:trailhead_mobile/features/you/domain/you_use_case_progress_calendar.dart';
import 'package:trailhead_mobile/features/you/presentation/widgets/progress_tab.dart';
import 'package:trailhead_mobile/features/you/state_management/you_bloc_activity_period.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/goals/domain/goals_repository_targets.dart';
import 'package:trailhead_mobile/features/goals/presentation/set_goals_sheet.dart';
import 'package:trailhead_mobile/features/goals/state_management/goals_bloc_edit_targets.dart';
import 'package:trailhead_mobile/shared/state_management/global/goals_cubit_targets.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/home_widget_weekly_summary.dart';
import 'package:trailhead_mobile/features/home/data/home_repository_implementation_dashboard.dart';
import 'package:trailhead_mobile/features/home/presentation/home_screen.dart';
import 'package:trailhead_mobile/features/home/presentation/widgets/aurora_background.dart';
import 'package:trailhead_mobile/features/home/state_management/home_bloc_dashboard.dart';
import 'package:trailhead_mobile/features/stats/application/ai_coach_service.dart';
import 'package:trailhead_mobile/features/onboarding/presentation/widgets/onboarding_widget_steps.dart';
import 'package:trailhead_mobile/features/onboarding/presentation/widgets/onboarding_widget_tour_previews.dart';
import 'package:trailhead_mobile/features/onboarding/state_management/onboarding_bloc_setup.dart';
import 'package:trailhead_mobile/features/run_tracking/presentation/widgets/run_tracking_widget_live_stats.dart';
import 'package:trailhead_mobile/features/run_tracking/presentation/widgets/run_tracking_widget_stop_sheet.dart';
import 'package:trailhead_mobile/features/run_tracking/state_management/run_tracking_state_live_session.dart';
import 'package:trailhead_mobile/features/shoes/domain/shoes_repository_inventory.dart';
import 'package:trailhead_mobile/features/shoes/presentation/widgets/shoes_widget_inventory_card.dart';
import 'package:trailhead_mobile/shared/state_management/global/distance_unit_cubit.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/shared/widgets/form_bottom_sheet.dart';
import 'package:trailhead_mobile/shared/widgets/form_sheet_number_field.dart';
import 'package:trailhead_mobile/features/audio/domain/audio_repository_ui_sounds.dart';
import 'package:trailhead_mobile/features/audio/domain/audio_use_case_play_ui_sound.dart';
import 'package:trailhead_mobile/features/run_tracking/presentation/widgets/run_tracking_widget_target_pace_sheet.dart';
import 'package:trailhead_mobile/shared/state_management/global/audio_cubit_ui_sounds.dart';
import 'package:trailhead_mobile/shared/widgets/shoe_photo.dart';

const colors = AppColors.dark;

Widget layoutHarness(
  Widget child, {
  double scale = 2,
  double keyboardHeight = 0,
}) => MaterialApp(
  theme: ThemeData.dark().copyWith(extensions: const [colors]),
  home: MediaQuery(
    data: MediaQueryData(
      textScaler: TextScaler.linear(scale),
      size: const Size(320, 480),
      viewInsets: EdgeInsets.only(bottom: keyboardHeight),
    ),
    child: Scaffold(resizeToAvoidBottomInset: false, body: child),
  ),
);

class LayoutWeatherRepository implements WeatherRepository {
  @override
  Future<WeatherConditions> getCurrentWeather() async =>
      const WeatherConditions(
        temperature: 18,
        windSpeed: 8,
        code: 0,
        isDay: true,
        city: 'Local',
      );
}

class LayoutRunTrackerCubit extends Cubit<RunTrackerState>
    implements RunTrackerCubit {
  LayoutRunTrackerCubit()
    : super(RunTrackerState(status: 'idle', targetPaceSPerKm: 330));

  @override
  void setTargetPace(int? paceS) =>
      emit(RunTrackerState(status: 'idle', targetPaceSPerKm: paceS));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class LayoutHapticsRepository implements HapticsRepository {
  @override
  bool get isEnabled => false;

  @override
  Future<bool> setEnabled(bool enabled) async => true;

  @override
  Future<void> play(HapticEffect effect) async {}
}

class LayoutAudioRepository implements AudioRepository {
  @override
  bool get isEnabled => false;
  @override
  Future<bool> setEnabled(bool enabled) async => true;
  @override
  Future<void> play(AudioCue cue) async {}
}

class LayoutGoalsRepository implements GoalsRepository {
  Goals stored = const Goals.empty();
  @override
  Future<Goals> load() async => stored;
  @override
  Future<void> save(Goals goals) async {
    stored = goals;
  }
}

class LayoutHomeRepository implements HomeDashboardRepository {
  @override
  Stream<HomeWeeklyData> watchWeek() => const Stream.empty();

  @override
  Future<AiCoachData> loadCoach() async => throw StateError('No coach data');

  @override
  Future<String?> loadTrend() async => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class LayoutRecordsRepository implements PersonalRecordsRepository {
  @override
  Stream<RecordGroup> watchRecords() => Stream.value(
    RecordGroup(
      bestEffort: [],
      manual: [
        PersonalRecord(
          id: '1',
          category: 'marathon',
          value: 14399,
          achievedAt: DateTime(2026, 11, 28),
          rank: 1,
          source: 'manual',
        ),
      ],
    ),
  );

  @override
  Future<PersonalRecord> addManualRecord(
    String category,
    double value,
    DateTime date,
    String? proofUrl,
  ) => throw UnsupportedError('Read-only layout fixture');

  @override
  Future<void> deleteManualRecord(String id) =>
      throw UnsupportedError('Read-only layout fixture');

  @override
  Future<bool> hasBestEffortForRun(String id) async => false;

  @override
  Future<void> recomputeBestEfforts() =>
      throw UnsupportedError('Read-only layout fixture');
}

void main() {
  setUpWidgets(WidgetTester tester, {Size size = const Size(320, 480)}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  testWidgets('bottom navigation centers Record and You subtabs', (
    tester,
  ) async {
    await setUpWidgets(tester);
    final pill = find.byType(NavigationTabBar);
    final bottomBar = find.byType(NavigationBottomBar);
    var actionTaps = 0;

    Future<void> show(
      MainTab tab, {
      required bool visible,
      bool isYouActivities = true,
      bool busy = false,
      bool fitChild = false,
    }) {
      final isImport = tab == MainTab.you;
      final navigation = NavigationBottomBar(
        selectedTab: tab,
        isYouActivities: isYouActivities,
        colors: colors,
        onTabSelected: (_) {},
        actionVisible: visible,
        actionBusy: busy,
        actionIcon: isImport ? Icons.download : Icons.auto_awesome,
        actionTooltip: isImport ? 'Import GPX activity files' : 'AI Coach',
        onActionTap: () => actionTaps++,
      );
      return tester.pumpWidget(
        layoutHarness(
          Scaffold(
            bottomNavigationBar: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: fitChild
                  ? FittedBox(fit: BoxFit.scaleDown, child: navigation)
                  : navigation,
            ),
          ),
        ),
      );
    }

    await show(MainTab.home, visible: true);
    await tester.pumpAndSettle();
    final barBounds = tester.getRect(bottomBar);
    final pillBounds = tester.getRect(pill);
    final actionCenter = tester.getCenter(find.byIcon(Icons.auto_awesome));
    expect(barBounds.height, 60);
    await tester.tapAt(actionCenter);
    expect(actionTaps, 1);

    await show(MainTab.record, visible: false);
    await tester.pump(const Duration(milliseconds: 32));
    expect(tester.getSize(pill), pillBounds.size);
    await tester.tapAt(actionCenter);
    expect(actionTaps, 1);
    await tester.pumpAndSettle();
    expect(tester.getRect(bottomBar), barBounds);
    final recordPillBounds = tester.getRect(pill);
    expect(recordPillBounds.center, barBounds.center);
    expect(recordPillBounds.size, pillBounds.size);
    expect(find.byIcon(Icons.auto_awesome), findsNothing);

    await show(MainTab.you, visible: true);
    await tester.pump(const Duration(milliseconds: 32));
    expect(tester.getSize(pill), pillBounds.size);
    await tester.pumpAndSettle();
    expect(tester.getRect(pill), pillBounds);
    expect(
      (tester.getCenter(find.byIcon(Icons.download)) - actionCenter).distance,
      lessThan(0.1),
    );
    await tester.tapAt(actionCenter);
    expect(actionTaps, 2);

    await show(MainTab.you, visible: true, busy: true);
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getRect(bottomBar), barBounds);
    expect(tester.getRect(pill), pillBounds);
    await tester.tapAt(actionCenter);
    expect(actionTaps, 2);
    expect(tester.takeException(), isNull);

    await show(MainTab.you, visible: false, isYouActivities: false);
    await tester.pumpAndSettle();
    expect(tester.getRect(pill), recordPillBounds);
    expect(find.byIcon(Icons.download), findsNothing);

    await show(MainTab.you, visible: false);
    await tester.pumpAndSettle();
    expect(tester.getRect(pill), pillBounds);

    // FittedBox measures its child with unbounded width before scaling it.
    await show(MainTab.home, visible: true, fitChild: true);
    await tester.pumpAndSettle();
    expect(tester.getSize(pill).width.isFinite, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Records keeps the benchmark explanation and add action readable',
    (tester) async {
      await setUpWidgets(tester);
      final repo = LayoutRecordsRepository();
      final records = StatsRecordsCubit(repo.watchRecords);
      final actions = YouBloc((_) async {})
        ..add(const ChangeRecordsMode(RecordsMode.manual));
      final units = DistanceUnitCubit();
      final hapticRepository = LayoutHapticsRepository();
      final haptics = HapticsCubit(
        hapticRepository,
        PlayHapticFeedback(hapticRepository),
      );
      addTearDown(haptics.close);
      addTearDown(records.close);
      addTearDown(actions.close);
      addTearDown(units.close);
      await tester.pumpWidget(
        layoutHarness(
          RepositoryProvider<CreateRecordEditor>.value(
            value: () => RecordEditorBloc(repo),
            child: MultiBlocProvider(
              providers: [
                BlocProvider.value(value: records),
                BlocProvider.value(value: actions),
                BlocProvider.value(value: haptics),
                BlocProvider.value(value: units),
              ],
              child: const RecordsTab(),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('ADD PR').hitTestable(), findsOneWidget);
      expect(
        find.text('Personal records logged manually by you'),
        findsOneWidget,
      );
      await tester.tap(find.text('ADD PR'));
      await tester.pumpAndSettle();
      expect(find.byType(FormBottomSheet), findsOneWidget);
      expect(find.byType(FormSheetNumberField), findsNWidgets(2));
      expect(find.byTooltip('Close benchmark editor'), findsOneWidget);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 220);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('SAVE BENCHMARK'));
      await tester.pump();
      expect(find.text('SAVE BENCHMARK').hitTestable(), findsOneWidget);
      expect(
        tester.getBottomRight(find.text('SAVE BENCHMARK')).dy,
        lessThanOrEqualTo(260),
      );
      final minutes = find.byType(TextField).first;
      await tester.ensureVisible(minutes);
      await tester.enterText(minutes, '45');
      Navigator.of(tester.element(minutes)).pop();
      await tester.pump();
      expect(find.byType(TextField), findsNWidgets(2));
      tester.view.resetViewInsets();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('ADD PR'));
      await tester.pumpAndSettle();
      final reopened = tester.widget<TextField>(find.byType(TextField).first);
      expect(reopened.controller?.text, '22');
    },
  );

  testWidgets('weather target pace stays on one line at 240 pixels', (
    tester,
  ) async {
    await setUpWidgets(tester);
    final weather = WeatherBloc(LayoutWeatherRepository());
    final tracker = LayoutRunTrackerCubit();
    final units = DistanceUnitCubit();
    final hapticRepository = LayoutHapticsRepository();
    final haptics = HapticsCubit(
      hapticRepository,
      PlayHapticFeedback(hapticRepository),
    );
    addTearDown(weather.close);
    addTearDown(tracker.close);
    addTearDown(units.close);
    addTearDown(haptics.close);
    await tester.pumpWidget(
      layoutHarness(
        MultiBlocProvider(
          providers: [
            BlocProvider.value(value: weather),
            BlocProvider<RunTrackerCubit>.value(value: tracker),
            BlocProvider.value(value: units),
            BlocProvider.value(value: haptics),
          ],
          child: const SingleChildScrollView(
            child: Center(
              child: SizedBox(width: 312, child: WeatherPaceCard()),
            ),
          ),
        ),
        scale: 1.3,
      ),
    );
    await tester.pumpAndSettle();
    final applied = find.text('TARGET PACE APPLIED TO RUNNER');
    final setPace = find.text('SET AS ACTIVE RUN TARGET PACE');
    expect(tester.renderObject<RenderParagraph>(applied).maxLines, 1);
    expect(
      tester.renderObject<RenderParagraph>(applied).didExceedMaxLines,
      isFalse,
    );
    await tester.ensureVisible(applied);
    await tester.tap(applied);
    await tester.pump();
    expect(tracker.state.targetPaceSPerKm, isNull);
    expect(tester.renderObject<RenderParagraph>(setPace).maxLines, 1);
    expect(
      tester.renderObject<RenderParagraph>(setPace).didExceedMaxLines,
      isFalse,
    );
    await tester.ensureVisible(setPace);
    await tester.tap(setPace);
    await tester.pump();
    expect(tracker.state.targetPaceSPerKm, 330);
  });

  testWidgets('Home coach labels wrap on a narrow screen with large text', (
    tester,
  ) async {
    await setUpWidgets(tester);
    await tester.pumpWidget(
      layoutHarness(
        SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: HomeCoachCard(
            coachData: AiCoachData(
              coachingFeedback: 'Take an easy day to recover.',
              fatigueFlag: 'Training load is high.',
              loadStatus: 'RECOVERY NEEDED',
            ),
            colors: colors,
          ),
        ),
      ),
    );
    final title = find.text('AI // ATHLETE COACH');
    final status = find.text('RECOVERY NEEDED');
    expect(
      tester.getTopLeft(status).dy,
      greaterThan(tester.getTopLeft(title).dy),
    );
    expect(find.text('Ask Coach'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Activity pace and its unit stay together in a narrow tile', (
    tester,
  ) async {
    await setUpWidgets(tester);
    await tester.pumpWidget(
      layoutHarness(
        const Center(
          child: SizedBox(
            width: 88,
            child: HistoryPrimaryMetric(
              label: 'AVG PACE',
              value: '180:06',
              unit: '/KM',
              highlighted: true,
            ),
          ),
        ),
      ),
    );

    final pace = find.text('180:06 /KM');
    expect(pace, findsOneWidget);
    expect(tester.renderObject<RenderParagraph>(pace).didExceedMaxLines, isFalse);
    expect(tester.getRect(pace).width, lessThanOrEqualTo(88.1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Activity charts contain signed elevation and keep metric colors', (
    tester,
  ) async {
    await setUpWidgets(tester);
    final start = DateTime.utc(2026, 12, 4);
    final points = [
      for (var i = 0; i < 3; i++)
        RunPointIsar()
          ..lat = 0
          ..lng = i * 0.003
          ..timestamp = start.add(Duration(minutes: 2 * i))
          ..speed = 3
          ..cadence = 160
          ..elevation = [-40.0, -24.0, -38.0][i],
    ];
    await tester.pumpWidget(
      layoutHarness(
        BlocProvider(
          create: (_) => DistanceUnitCubit(),
          child: SingleChildScrollView(
            child: RunChartsSection(
              run: RunIsar()..avgPaceSPerKm = 800,
              points: points,
            ),
          ),
        ),
      ),
    );

    final charts = tester.widgetList<RunMetricChart>(
      find.byType(RunMetricChart),
    );
    expect(
      {for (final chart in charts) chart.type: chart.color},
      {
        MetricType.pace: Colors.blueAccent,
        MetricType.cadence: Colors.pinkAccent,
        MetricType.elevation: Colors.grey.shade400,
      },
    );
    final lineCharts = tester.widgetList<LineChart>(find.byType(LineChart));
    final elevation = lineCharts.last.data;
    expect(elevation.minY, lessThan(-40));
    expect(elevation.maxY, inExclusiveRange(-24, 0));
    expect(elevation.clipData, const FlClipData.all());
    final pace = lineCharts.first.data;
    expect(pace.minY, lessThan(-800));
    expect(pace.extraLinesData.horizontalLines.single.y, -800);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home mileage chart fits its title, readout, and seven days', (
    tester,
  ) async {
    await setUpWidgets(tester);
    await tester.pumpWidget(
      layoutHarness(
        const SingleChildScrollView(
          child: HomeDistanceChart(
            chartData: [8.2, 0, 11.2, 90.2, 4.1, 0, 2.3],
            colors: colors,
            useMiles: false,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('PEAK: 90.2 KM'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'weekly distance and all seven bars stay side by side with larger text',
    (tester) async {
      await setUpWidgets(tester);
      await tester.pumpWidget(
        layoutHarness(
          SingleChildScrollView(
            child: HomeWeeklySummary(
              colors: colors,
              useMiles: true,
              summary: (
                distanceKm: 1234.0,
                runCount: 109,
                streakDays: 325,
                chartData: List.filled(7, 1.0),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('325 DAY STREAK'), findsOneWidget);
      final distance = tester.getRect(find.text('766.8'));
      final monday = tester.getRect(find.text('M'));
      final sunday = tester.getRect(find.text('S').last);
      expect(distance.right, lessThan(monday.left));
      final distanceRows = find.ancestor(
        of: find.text('766.8'),
        matching: find.byType(Row),
      );
      final weekdayRows = find.ancestor(
        of: find.text('M'),
        matching: find.byType(Row),
      );
      expect(
        distanceRows.evaluate().toSet().intersection(
          weekdayRows.evaluate().toSet(),
        ),
        hasLength(1),
      );
      expect(monday.center.dy, closeTo(sunday.center.dy, 1));
      expect(sunday.left, greaterThan(monday.right));
      final activityCount = tester.getRect(find.text('109'));
      final avgDistance = tester.getRect(find.text('7.0 MI'));
      final activeDays = tester.getRect(find.text('7 / 7'));
      expect(avgDistance.top, closeTo(activityCount.top, 1));
      expect(avgDistance.top, closeTo(activeDays.top, 1));
      expect(
        avgDistance.center.dx,
        closeTo((activityCount.center.dx + activeDays.center.dx) / 2, 1),
      );
    },
  );

  testWidgets(
    'the guide keeps permission status green while background access is pending',
    (tester) async {
      await setUpWidgets(tester);
      final backgroundAction = find.text('ALLOW BACKGROUND LOCATION');
      final foregroundReady = find.text('✓ LOCATION & MOTION READY');
      Future<void> show(OnboardingStatus status) async {
        await tester.pumpWidget(
          layoutHarness(
            Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                height: 250,
                child: OnboardingPermissionsStep(
                  colors: colors,
                  isActive: true,
                  pageOffset: 0,
                  totalSteps: 5,
                  status: status,
                  onRequest: () => fail('Foreground access is already granted'),
                  onRequestBackground: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await show(OnboardingStatus.backgroundRequired);
      expect(tester.widget<Text>(foregroundReady).style?.color, colors.success);
      await tester.ensureVisible(backgroundAction);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(backgroundAction.hitTestable(), findsOneWidget);

      await show(OnboardingStatus.requestingBackground);
      expect(tester.widget<Text>(foregroundReady).style?.color, colors.success);
      expect(find.text('CHECKING BACKGROUND LOCATION'), findsOneWidget);

      await show(OnboardingStatus.alreadyGranted);
      final allReady = find.text('✓ TRACKING PERMISSIONS READY');
      expect(tester.widget<Text>(allReady).style?.color, colors.success);
      expect(backgroundAction, findsNothing);
    },
  );

  testWidgets(
    'running, gear, and predictions tour cards wrap at larger text sizes',
    (tester) async {
      await setUpWidgets(tester);
      for (final preview in [
        onboardingTrackingPreview,
        onboardingShoePreview,
        onboardingPredictionsPreview,
      ]) {
        await tester.pumpWidget(
          layoutHarness(
            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: preview(colors),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'Set Goals avoids resizing Home during keyboard dismissal and saves edits',
    (tester) async {
      const size = Size(360, 480);
      await setUpWidgets(tester, size: size);
      final repo = LayoutGoalsRepository();
      final goals = GoalsCubit(repo);
      addTearDown(goals.close);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetViewInsets);
      final home = find.byType(HomeScreen);
      final dashboardScroll = find.descendant(
        of: home,
        matching: find.byType(SingleChildScrollView),
      );
      final aurora = find.byType(AuroraBackground);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark().copyWith(extensions: const [colors]),
          home: BlocProvider.value(
            value: goals,
            child: MultiRepositoryProvider(
              providers: [
                RepositoryProvider<CreateEditGoalsBloc>.value(
                  value: () => EditGoalsBloc(goals.saveGoals),
                ),
                RepositoryProvider<CreateHomeBloc>.value(
                  value: () => HomeBloc(LayoutHomeRepository()),
                ),
                RepositoryProvider<CreateWeatherBloc>.value(
                  value: () => WeatherBloc(LayoutWeatherRepository()),
                ),
              ],
              child: Stack(
                children: [
                  MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1,
                    child: const HomeScreen(),
                  ),
                  Positioned(
                    left: 0,
                    bottom: 0,
                    child: Builder(
                      builder: (context) => TextButton(
                        onPressed: () => SetGoalsSheet.show(context, colors),
                        child: const Text('Open goal editor'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final dashboardRect = tester.getRect(dashboardScroll);
      await tester.tap(find.text('Open goal editor'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(FormBottomSheet), findsOneWidget);
      expect(find.byType(FormSheetNumberField), findsNWidgets(2));
      expect(find.byTooltip('Close goal editor'), findsOneWidget);
      final target = find.byType(TextField).first;
      await tester.enterText(target, '7500');
      tester.view.viewInsets = const FakeViewPadding(bottom: 235);
      await tester.pumpAndSettle();
      final save = find.text('SAVE GOALS');
      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      expect(tester.getBottomRight(save).dy, lessThanOrEqualTo(245));
      expect(save.hitTestable(), findsOneWidget);
      for (final inset in [235.0, 180.0, 90.0, 20.0, 0.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.getRect(dashboardScroll), dashboardRect);
        expect(TickerMode.of(tester.element(aurora)), isFalse);
      }
      expect(tester.takeException(), isNull);
      expect(tester.widget<TextField>(target).controller?.text, '7500');
      await tester.ensureVisible(save);
      await tester.pump();
      await tester.tap(save);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(save, findsNothing);
      expect(TickerMode.of(tester.element(aurora)), isTrue);
      expect(repo.stored.dailyGoalTarget, 7500);
      await tester.tap(find.text('Open goal editor'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller?.text,
        '7500',
      );
    },
  );

  testWidgets('browsing months leaves the week chart and reports in place', (
    tester,
  ) async {
    await setUpWidgets(tester);
    final units = DistanceUnitCubit();
    final hapticsRepo = LayoutHapticsRepository();
    final haptics = HapticsCubit(hapticsRepo, PlayHapticFeedback(hapticsRepo));
    addTearDown(units.close);
    addTearDown(haptics.close);
    final requests = <(DateTime, DateTime)>[];
    final now = DateTime.now();
    final chartStart = startOfProgressWindow(now);
    final chartPeriod = (chartStart, endOfProgressWindow(chartStart));
    final currentMonth = startOfActivityMonth(now);
    await tester.pumpWidget(
      layoutHarness(
        RepositoryProvider<CreatePeriodActivitiesBloc>.value(
          value: (start, end) {
            requests.add((start, end));
            return PeriodActivitiesBloc(Stream.value(const []));
          },
          child: MultiBlocProvider(
            providers: [
              BlocProvider.value(value: units),
              BlocProvider.value(value: haptics),
            ],
            child: const ProgressTab(runs: []),
          ),
        ),
        scale: 1,
      ),
    );
    await tester.pumpAndSettle();
    final chart = find.byType(BarChart);
    final originalChart = tester.widget<BarChart>(chart);
    final reports = tester.widget<Text>(find.text('Weekly Reports'));
    final previous = find.byTooltip('Previous month');

    for (var offset = 1; offset <= 4; offset++) {
      await tester.ensureVisible(previous);
      await tester.pumpAndSettle();
      await tester.tap(previous);
      await tester.pumpAndSettle();
      expect(requests.last, (
        startOfActivityMonth(currentMonth, offset: -offset),
        startOfActivityMonth(currentMonth, offset: 1 - offset),
      ));
      expect(tester.widget<BarChart>(chart), same(originalChart));
      expect(tester.widget<Text>(find.text('Weekly Reports')), same(reports));
    }
    expect(requests.where((period) => period == chartPeriod), hasLength(1));
    expect(requests, hasLength(6));
  });

  testWidgets('target pace stays on one line and adjusts by ten seconds', (
    tester,
  ) async {
    await setUpWidgets(tester);
    final tracker = LayoutRunTrackerCubit()..setTargetPace(null);
    final audioRepo = LayoutAudioRepository();
    final hapticsRepo = LayoutHapticsRepository();
    final audio = AudioCubit(audioRepo, PlayUiSound(audioRepo));
    final haptics = HapticsCubit(hapticsRepo, PlayHapticFeedback(hapticsRepo));
    addTearDown(tracker.close);
    addTearDown(audio.close);
    addTearDown(haptics.close);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<RunTrackerCubit>.value(value: tracker),
          BlocProvider.value(value: audio),
          BlocProvider.value(value: haptics),
        ],
        child: layoutHarness(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => TargetPaceSheet.show(context, colors),
              child: const Text('Pace'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pace'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<BottomSheet>(find.byType(BottomSheet)).backgroundColor,
      colors.surface,
    );
    expect(
      find.descendant(
        of: find.byType(TargetPaceSheet),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
    );
    final plus = find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == 'Faster',
    );
    expect(find.text('None'), findsOneWidget);
    await tester.tap(plus);
    await tester.pumpAndSettle();
    expect(tracker.state.targetPaceSPerKm, 350);

    await tester.tap(find.byTooltip('Slower'));
    await tester.pumpAndSettle();
    expect(tracker.state.targetPaceSPerKm, 360);
    final pace = tester.renderObject<RenderParagraph>(find.text('06:00/km'));
    expect(pace.maxLines, 1);
    expect(pace.didExceedMaxLines, isFalse);
    expect(tester.takeException(), isNull);

    tracker.setTargetPace(10);
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(plus).onPressed, isNull);
    await tester.tap(find.text('Clear Target Pace'));
    await tester.pumpAndSettle();
    expect(tracker.state.targetPaceSPerKm, isNull);
    await tester.tap(find.text('Set Default (06:00/km)'));
    await tester.pumpAndSettle();
    expect(tracker.state.targetPaceSPerKm, 360);
  });

  testWidgets('run metrics and finish sheet remain usable with large text', (
    tester,
  ) async {
    await setUpWidgets(tester);
    final units = DistanceUnitCubit(useMiles: true);
    addTearDown(units.close);
    await tester.pumpWidget(
      layoutHarness(
        BlocProvider.value(
          value: units,
          child: SingleChildScrollView(
            child: RunLiveStats(
              colors: colors,
              trackerState: RunTrackerState(
                status: 'running',
                durationS: 7275,
                distanceM: 35000,
                currentSplitPaceSPerKm: 240,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('Split avg. (/mi)'), findsOneWidget);
    expect(find.text('06:26'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      layoutHarness(const RunStopSheet(colors: colors, activityType: 'run')),
    );
    expect(find.text('Finish & Save'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'share preview keeps the editor controls accessible at large text',
    (tester) async {
      await setUpWidgets(tester);
      final units = DistanceUnitCubit();
      addTearDown(units.close);
      await tester.pumpWidget(
        layoutHarness(
          BlocProvider.value(
            value: units,
            child: ShareActivityScreen(
              run: RunIsar()
                ..distanceM = 42000
                ..durationS = 12345,
              points: const [],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Take Photo'), findsOneWidget);
      await tester.ensureVisible(find.text('ROUTE ACCENT'));
      await tester.pump();
      expect(find.text('ROUTE ACCENT').hitTestable(), findsOneWidget);
    },
  );

  testWidgets('weather details wrap long locality names and scroll to advice', (
    tester,
  ) async {
    await setUpWidgets(tester);
    final pacing = WeatherPacing.forConditions(
      const WeatherConditions(
        temperature: 27,
        windSpeed: 25,
        code: 96,
        isDay: true,
        city: 'Very Long Locality Name Near The Outer Western Suburbs',
      ),
    );
    await tester.pumpWidget(
      layoutHarness(HomeWeatherDetails(colors: colors, data: pacing)),
    );
    await tester.ensureVisible(find.text('COACH ADVICE'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('COACH ADVICE').hitTestable(), findsOneWidget);
  });

  testWidgets('long shoe names leave space for the photo and gear menu', (
    tester,
  ) async {
    await setUpWidgets(tester);
    await tester.pumpWidget(
      layoutHarness(
        const SingleChildScrollView(
          child: ShoeInventoryCard(
            shoe: ShoeGear(
              id: 1,
              name: 'Limited edition long distance training shoe',
              brand: 'Very Long Brand Name',
            ),
            colors: colors,
          ),
        ),
      ),
    );
    expect(find.byType(ShoePhoto), findsOneWidget);
    expect(find.byTooltip('Shoe actions'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
