import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/haptics/domain/haptics_repository_feedback.dart';
import 'package:trailhead_mobile/features/haptics/domain/haptics_use_case_play_feedback.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/you/domain/you_use_case_filter_activities.dart';
import 'package:trailhead_mobile/features/you/presentation/widgets/you_widget_activity_filter_bar.dart';
import 'package:trailhead_mobile/features/you/state_management/you_bloc_activity_filter.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';

class _FakeHapticsRepository implements HapticsRepository {
  @override
  bool get isEnabled => false;

  @override
  Future<void> play(HapticEffect effect) async {}

  @override
  Future<bool> setEnabled(bool enabled) async => true;
}

HapticsCubit _makeHapticsCubit() {
  final repo = _FakeHapticsRepository();
  return HapticsCubit(repo, PlayHapticFeedback(repo));
}

RunIsar _makeRun(int id, DateTime start, {String type = 'run', double distM = 5000}) {
  return RunIsar()
    ..id = id
    ..clientRunId = 'run_$id'
    ..title = 'Run $id'
    ..activityType = type
    ..startTime = start
    ..distanceM = distM
    ..durationS = 1500
    ..avgPaceSPerKm = 300;
}

void main() {
  test('filterAndSortActivities filters inclusively by dateRange', () {
    final runs = [
      _makeRun(1, DateTime(2026, 12, 1, 23, 59)),
      _makeRun(2, DateTime(2026, 12, 5, 0, 0)),
      _makeRun(3, DateTime(2026, 12, 10, 12, 0)),
      _makeRun(4, DateTime(2026, 12, 15, 23, 59)),
      _makeRun(5, DateTime(2026, 12, 16, 0, 0)),
    ];

    final result = filterAndSortActivities(
      runs,
      ActivityQuery(
        dateRange: DateTimeRange(
          start: DateTime(2026, 12, 5),
          end: DateTime(2026, 12, 15),
        ),
      ),
    );

    expect(result.map((r) => r.id).toList(), [4, 3, 2]);
  });

  testWidgets('date range modal opens from filter sheet and applies preset', (tester) async {
    final filterBloc = YouActivityFilterBloc();
    addTearDown(filterBloc.close);

    final theme = ThemeData.dark().copyWith(extensions: const [AppColors.dark]);

    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<YouActivityFilterBloc>.value(value: filterBloc),
          BlocProvider<HapticsCubit>(create: (_) => _makeHapticsCubit()),
        ],
        child: MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: YouActivityFilterBar(colors: AppColors.dark),
          ),
        ),
      ),
    );

    // Open Sort & Filter sheet
    await tester.tap(find.byType(InkWell).first);
    await tester.pumpAndSettle();

    expect(find.text('DATE RANGE'), findsOneWidget);
    expect(find.text('Any dates'), findsOneWidget);

    // Open Date Range modal
    await tester.tap(find.text('Any dates'));
    await tester.pumpAndSettle();

    expect(find.text('Select Date Range'), findsOneWidget);

    // Tap preset and Apply
    await tester.tap(find.text('Last 7d'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('APPLY'));
    await tester.pumpAndSettle();

    expect(filterBloc.state.dateRange, isNotNull);
  });
}
