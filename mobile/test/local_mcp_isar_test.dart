import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trailhead_mobile/features/ai/data/ai_service_local_mcp_tools.dart';
import 'package:trailhead_mobile/features/ai/domain/local_mcp_server.dart';
import 'package:trailhead_mobile/features/goals/domain/goals_repository_targets.dart';
import 'package:trailhead_mobile/features/goals/domain/goals_use_case_calculate_progress.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/shoes/data/models/shoe_isar.dart';
import 'package:trailhead_mobile/features/stats/data/models/personal_record_isar.dart';

class _FakeGoalsRepository implements GoalsRepository {
  @override
  Future<Goals> load() async => const Goals(
    dailyGoalMetric: 'distance',
    dailyGoalTarget: 10,
    monthlyGoalMetric: 'distance',
    monthlyGoalTarget: 100,
  );

  @override
  Future<void> save(Goals goals) async {}
}

class _FakeGoalProgressRepository implements GoalProgressRepository {
  @override
  Stream<GoalProgressData> watch(GoalMetrics metrics) =>
      Stream.value((dailyProgress: 5.0, monthlyProgress: 42.0));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'createLocalMcpServer registers and executes all 8 standard tools against Isar',
    () async {
      await Isar.initializeIsarCore(
        libraries: {Abi.current(): File('libisar.dylib').absolute.path},
      );
      final dir = await Directory.systemTemp.createTemp('trailhead-mcp');
      final db = await Isar.open(
        [RunIsarSchema, ShoeIsarSchema, PersonalRecordIsarSchema],
        directory: dir.path,
        name: 'mcp-test',
      );
      SharedPreferences.setMockInitialValues({'use_miles': false});
      final prefs = await SharedPreferences.getInstance();
      addTearDown(() async {
        await db.close();
        await dir.delete(recursive: true);
      });

      final now = DateTime(2026, 4, 15, 12); // Wednesday
      await db.writeTxn(() async {
        await db.shoeIsars.put(
          ShoeIsar()
            ..clientShoeId = 'shoe-1'
            ..name = 'Daily Trainer'
            ..isActive = true,
        );
        await db.personalRecordIsars.put(
          PersonalRecordIsar()
            ..category = '5k'
            ..runId = 'r-this-week'
            ..value = 1500
            ..rank = 1
            ..achievedAt = DateTime(2026, 4, 14, 7),
        );
        await db.runIsars.putAll([
          RunIsar()
            ..clientRunId = 'r-this-week'
            ..clientShoeId = 'shoe-1'
            ..activityType = 'run'
            ..status = 'completed'
            ..distanceM = 5000
            ..durationS = 1500
            ..startTime = DateTime(2026, 4, 14, 7),
          // Restored row with null status should be included.
          RunIsar()
            ..clientRunId = 'r-restored-null'
            ..clientShoeId = 'shoe-1'
            ..activityType = 'run'
            ..status = null
            ..distanceM = 10000
            ..durationS = 3300
            ..startTime = DateTime(2026, 4, 8, 7),
          // Walk in prior month.
          RunIsar()
            ..clientRunId = 'w-last-month'
            ..activityType = 'walk'
            ..status = 'completed'
            ..distanceM = 3000
            ..durationS = 2400
            ..startTime = DateTime(2026, 3, 20, 18),
          // In-progress row should be excluded.
          RunIsar()
            ..clientRunId = 'r-active'
            ..activityType = 'run'
            ..status = 'running'
            ..distanceM = 2000
            ..durationS = 600
            ..startTime = DateTime(2026, 4, 15, 11),
        ]);
      });

      final server = createLocalMcpServer(
        isar: db,
        goals: _FakeGoalsRepository(),
        progress: _FakeGoalProgressRepository(),
        prefs: prefs,
        clock: () => now,
      );

      for (final name in LocalMcpServer.standardToolNames) {
        expect(server.hasTool(name), isTrue, reason: 'Missing tool $name');
      }

      final recent = await server.call(
        const LocalMcpCall(
          name: 'get_recent_activities',
          arguments: {'limit': 10, 'type': 'run'},
        ),
      );
      expect(recent.ok, isTrue);
      expect(recent.data['count'], 2);
      expect(recent.summary, contains('25m 00s'));
      expect(recent.summary, contains('05:00/km'));
      expect(recent.summary, contains('10.00 km'));

      final weekly = await server.call(
        const LocalMcpCall(
          name: 'get_weekly_stats',
          arguments: {'type': 'run'},
        ),
      );
      expect(weekly.ok, isTrue);
      expect((weekly.data['this_week'] as Map)['count'], 1);
      expect((weekly.data['last_week'] as Map)['count'], 1);

      final monthly = await server.call(
        const LocalMcpCall(name: 'get_monthly_stats'),
      );
      expect(monthly.ok, isTrue);
      expect((monthly.data['this_month'] as Map)['count'], 2);
      expect((monthly.data['last_month'] as Map)['count'], 1);

      final goalsResult = await server.call(
        const LocalMcpCall(name: 'get_goal_progress'),
      );
      expect(goalsResult.ok, isTrue);
      expect(goalsResult.summary, contains('5.0 of 10.0 km · 50%'));
      expect(goalsResult.summary, contains('42.0 of 100.0 km · 42%'));

      final records = await server.call(
        const LocalMcpCall(name: 'get_personal_records'),
      );
      expect(records.ok, isTrue);
      expect(records.data['source'], 'stored');
      expect(records.summary, contains('5k'));
      expect(records.summary, contains('25m 00s'));

      final shoes = await server.call(
        const LocalMcpCall(name: 'get_shoe_stats'),
      );
      expect(shoes.ok, isTrue);
      expect(shoes.summary, contains('Daily Trainer'));
      expect(shoes.summary, contains('15.00 km'));

      final longest = await server.call(
        const LocalMcpCall(
          name: 'get_longest_activities',
          arguments: {'limit': 2, 'type': 'run'},
        ),
      );
      expect(longest.ok, isTrue);
      final longestItems = longest.data['items'] as List;
      expect(longestItems.first['distance_km'], 10.0);

      final forecast = await server.call(
        const LocalMcpCall(
          name: 'get_pace_forecast',
          arguments: {'type': 'run'},
        ),
      );
      expect(forecast.ok, isTrue);
      expect(forecast.data['available'], isFalse);

      final denied = await server.call(
        const LocalMcpCall(name: 'delete_everything'),
      );
      expect(denied.ok, isFalse);
    },
    skip: !File('libisar.dylib').existsSync(),
  );
}
