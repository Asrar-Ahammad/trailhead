import 'dart:async';
import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trailhead_mobile/features/ai/application/local_engine.dart';
import 'package:trailhead_mobile/features/ai/data/model_library.dart';
import 'package:trailhead_mobile/features/ai/domain/activity_evidence.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

class DelayedArtifact extends ModelArtifact {
  DelayedArtifact() : super('sample', 'test', 'unused', 'unused', 1);
  final started = Completer<void>(), done = Completer<bool>();
  @override
  Future<bool> verify(File source) {
    started.complete();
    return done.future;
  }
}

class CountingEngine extends LocalEngine {
  int calls = 0;
  @override
  Future<String?> analyze(String path, ActivityEvidence evidence) async {
    calls++;
    return null;
  }
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'battery saver suppresses benchmark and workout cancels inference',
    () async {
      SharedPreferences.setMockInitialValues({});
      final engine = CountingEngine();
      final library = ModelLibrary(
        await SharedPreferences.getInstance(),
        engine,
        root: Directory.systemTemp,
      );
      addTearDown(library.close);
      await library.setPower(LocalPower.saver);
      final artifact = DelayedArtifact();
      await library.benchmark(artifact);
      expect(artifact.started.isCompleted, isFalse);
      expect(library.power, LocalPower.saver);
      library.prioritizeWorkout();
      expect(engine.cancelled, isTrue);
    },
  );
  test('workout started during verification blocks benchmark', () async {
    SharedPreferences.setMockInitialValues({});
    bool tracking = false;
    final engine = CountingEngine();
    final library = ModelLibrary(
      await SharedPreferences.getInstance(),
      engine,
      root: Directory.systemTemp,
      tracking: () => tracking,
    );
    addTearDown(library.close);
    final artifact = DelayedArtifact();
    final pending = library.benchmark(artifact);
    await artifact.started.future;
    tracking = true;
    artifact.done.complete(true);
    await pending;
    expect(engine.calls, 0);
    expect(library.locked, isFalse);
  });
  test('background request does not open a model', () async {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    final evidence = ActivityEvidence.build(
      RunIsar()
        ..status = 'completed'
        ..distanceM = 5000
        ..durationS = 1800,
      [],
    )!;
    final engine = LocalEngine();
    expect(await engine.analyze('missing.gguf', evidence), isNull);
    expect(engine.busy, isFalse);
  });
}
