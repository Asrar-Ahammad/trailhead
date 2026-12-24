import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trailhead_mobile/features/ai/data/ai_usage.dart';
import 'package:trailhead_mobile/features/ai/data/ai_privacy_repository.dart';

void main() {
  test('counts concurrent model responses without keeping content', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final usage = AiUsage(prefs);
    expect(usage.last, isNull);
    await AiUsage.record(remote: false);
    expect(usage.last, isNull);
    await Future.wait(List.generate(5, (_) => AiUsage.record(remote: true)));
    expect(usage.local, 1);
    expect(usage.cloud, 5);
    expect(usage.last, isNotNull);
    expect(prefs.getKeys(), hasLength(3));
    expect(prefs.getKeys(), everyElement(startsWith('ai_')));
  });
  test('storage excludes links and handles absent cache', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final sub = await Directory('${dir.path}/a').create();
    await File('${sub.path}/model').writeAsBytes([1, 2, 3]);
    await Link('${dir.path}/link').create(sub.path);
    expect(await directoryBytes(dir), 3);
    await sub.delete(recursive: true);
    expect(await directoryBytes(sub), 0);
  });
}
