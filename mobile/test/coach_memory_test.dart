import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trailhead_mobile/features/ai/data/coach_memory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('explicit memory consent, correction, expiry and erasure', () async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final store = CoachMemory(await SharedPreferences.getInstance());
    await expectLater(store.save(0, 'Alex'), throwsFormatException);
    await store.enable(true);
    await store.allow(0, true);
    await expectLater(store.save(0, 'API key secret'), throwsFormatException);
    await store.save(0, 'Alex');
    await store.allow(3, true);
    await store.save(3, 'Walk every Sunday');
    expect(await store.recall('my saved goals'), contains('Walk every Sunday'));
    expect(await store.recall('my saved goals'), isNot(contains('Alex')));
    await store.allow(3, false);
    expect(
      await store.recall('what do you remember'),
      isNot(contains('Walk every Sunday')),
    );
    expect(await store.recall('goal progress'), isNull);
    expect(await store.personalize('5 km'), contains('Alex'));
    await store.save(
      0,
      'Al',
      expiresAt: DateTime.now().add(const Duration(days: 1)),
    );
    expect((await store.read(0))?['value'], 'Al');
    expect(
      await store.read(0, at: DateTime.now().add(const Duration(days: 2))),
      isNull,
    );
    await store.save(0, 'Alex');
    await store.enable(false);
    expect(await store.personalize('5 km'), '5 km');
    await store.clear();
    expect(await store.read(0), isNull);
  });

  test('persists responseLength and supports optional assistantName', () async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final store = CoachMemory(await SharedPreferences.getInstance());

    expect(store.responseLength, 'balanced');
    await expectLater(
      store.setResponseLength('verbose'),
      throwsArgumentError,
    );

    await store.setResponseLength('concise');
    expect(store.responseLength, 'concise');
    expect(await store.loadResponseLength(), 'concise');

    final personalized = await store.personalize(
      'Great run!',
      assistantName: 'Trail Coach',
    );
    expect(personalized, contains('Trail Coach:'));
    expect(personalized, contains('Great run!'));

    await store.clear();
    expect(store.responseLength, 'balanced');
  });
}
