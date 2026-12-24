import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:trailhead_mobile/features/ai/data/plan_store.dart';
import 'package:trailhead_mobile/features/ai/data/training_journal.dart';
import 'package:trailhead_mobile/features/ai/domain/training_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  final start = DateTime(2028, 2, 28);
  final p = TrainingPlan.create(
    goal: '5 km',
    activity: 'Run',
    experience: 'Regular',
    minutes: 20,
    start: start,
    target: day(start, 7),
    weekdays: {1, 3},
  );
  test('missed days do not increase load or overwrite sessions', () {
    expect(p.sessions.length, 3);
    expect(
      () => p.change(dayKey(start), day(start, 1), moveTo: day(start, 2)),
      throwsArgumentError,
    );
    final moved = p.change(dayKey(start), day(start, 1), moveTo: day(start, 1));
    expect(moved.sessions['2028-02-29'], false);
    expect(moved.minutes, 20);
    expect(moved.sessions.length, 3);
    expect(
      () => p.revise(paused: true).change(dayKey(start), start),
      throwsStateError,
    );
    expect(() => p.change(dayKey(day(start, 2)), start), throwsStateError);
  });
  test('restore, undo and erase revisions', () async {
    const store = PlanStore();
    await store.write([p.change(dayKey(start), start), p]);
    final history = await store.read();
    expect(history.first.sessions[dayKey(start)], true);
    await store.write(history.sublist(1));
    expect((await store.read()).single.sessions[dayKey(start)], false);
    await store.write([]);
    expect(await store.read(), isEmpty);
  });
  test('journal edit and clear leave plan intact', () async {
    const journal = TrainingJournal();
    await const PlanStore().write([p]);
    await journal.save('id', {'Effort': 4});
    await journal.save('id', {'Effort': 2});
    expect((await journal.read('id'))['Effort'], 2);
    await journal.clear();
    expect(await journal.read('id'), isEmpty);
    expect(await const PlanStore().read(), hasLength(1));
  });
}
