import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/user_memory_snapshot.dart';

void main() {
  group('UserMemorySnapshot', () {
    test('JSON round-trip preserves fields and enforces list caps', () {
      final snapshot = UserMemorySnapshot(
        dateKey: '2026-05-10',
        updatedAt: '2026-05-10T02:00:00.000Z',
        distanceUnit: 'mi',
        profile: const UserMemoryProfile(
          preferredName: 'Asha',
          age: 29,
          gender: 'Female',
        ),
        lifetime: const UserMemoryLifetime(
          runCount: 42,
          walkCount: 18,
          runDistanceM: 320500,
          walkDistanceM: 45000,
          runDurationS: 112000,
          walkDurationS: 29000,
          longestRunM: 21100,
          longestWalkM: 8000,
          totalSteps: 540000,
        ),
        recent7d: const UserMemoryWindow(
          runCount: 3,
          walkCount: 1,
          runDistanceM: 24000,
          walkDistanceM: 4000,
          avgRunPaceSPerKm: 315,
        ),
        recent28d: const UserMemoryWindow(
          runCount: 12,
          walkCount: 5,
          runDistanceM: 96000,
          walkDistanceM: 18000,
          avgRunPaceSPerKm: 320,
        ),
        personalRecords: List.generate(15, (i) => 'PR $i'),
        goals: const ['Daily steps: 8000', 'Monthly distance: 100 km'],
        shoes: List.generate(8, (i) => 'Shoe $i'),
        trainingPlan: 'Half marathon (active, 40% complete, 12/30 sessions)',
        journalSummary: const UserMemoryJournalSummary(
          entryCount: 5,
          avgEffort: 3.4,
          avgEnergy: 4.0,
          avgMood: 4.2,
          avgSleep: 3.8,
          avgSatisfaction: 4.6,
          discomfortCount: 1,
        ),
        recentActivities: List.generate(14, (i) => '2026-05-01 run 5.0 km 25m'),
        explicitNotes: const {'Fitness goals': 'Sub-2h half marathon'},
      );

      final roundTripped = UserMemorySnapshot.fromJson(snapshot.toJson());
      expect(roundTripped.schemaVersion, 2);
      expect(roundTripped.dateKey, '2026-05-10');
      expect(roundTripped.source, 'nightly_local_sync');
      expect(roundTripped.distanceUnit, 'mi');
      expect(roundTripped.profile.preferredName, 'Asha');
      expect(roundTripped.profile.age, 29);
      expect(roundTripped.lifetime.runCount, 42);
      expect(roundTripped.recent7d.avgRunPaceSPerKm, 315);
      expect(roundTripped.personalRecords.length, 12);
      expect(roundTripped.shoes.length, 6);
      expect(roundTripped.recentActivities.length, 10);
      expect(roundTripped.journalSummary.discomfortCount, 1);
      expect(roundTripped.explicitNotes['Fitness goals'], 'Sub-2h half marathon');
    });

    test('toPromptContext sanitizes NaN/Infinity and respects maxChars', () {
      final snapshot = UserMemorySnapshot(
        dateKey: '2026-05-10',
        updatedAt: '2026-05-10T02:00:00.000Z',
        lifetime: const UserMemoryLifetime(
          runCount: 10,
          runDistanceM: double.nan,
          walkDistanceM: double.infinity,
          longestRunM: double.negativeInfinity,
        ),
        recent7d: const UserMemoryWindow(
          runCount: 2,
          runDistanceM: 10000,
          avgRunPaceSPerKm: double.nan,
        ),
        recent28d: const UserMemoryWindow(
          runCount: 8,
          runDistanceM: 40000,
          avgRunPaceSPerKm: double.infinity,
        ),
        journalSummary: const UserMemoryJournalSummary(
          entryCount: 3,
          avgEffort: double.nan,
          avgEnergy: double.infinity,
        ),
        recentActivities: List.generate(
          10,
          (i) => '2026-05-${(i + 1).toString().padLeft(2, '0')} run 10.0 km 50m (5:00/km) extra details',
        ),
      );

      final full = snapshot.toPromptContext(maxChars: 1800);
      expect(full.contains('NaN'), isFalse);
      expect(full.contains('Infinity'), isFalse);
      expect(full.length, lessThanOrEqualTo(1800));

      final truncated = snapshot.toPromptContext(maxChars: 160);
      expect(truncated.length, lessThanOrEqualTo(160));
      expect(truncated.contains('NaN'), isFalse);
      expect(truncated.contains('Infinity'), isFalse);
      expect(truncated.endsWith('...'), isTrue);

      expect(snapshot.toPromptContext(maxChars: 0), isEmpty);
      expect(snapshot.toPromptContext(maxChars: 3).length, 3);
    });
  });
}
