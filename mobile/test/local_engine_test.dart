import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/activity_evidence.dart';
import 'package:trailhead_mobile/features/ai/application/local_engine.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final path = Platform.environment['TRAILHEAD_TEST_GGUF'];
  test(
    'real GGUF selects a valid highlight and reflection',
    () async {
      final e = ActivityEvidence.build(
        RunIsar()
          ..status = 'completed'
          ..distanceM = 5000
          ..durationS = 1800
          ..stepCount = 4800,
        [],
      )!;
      final engine = LocalEngine();
      final result = await engine.analyze(path!, e);
      expect(result, contains('06:00/km'));
      expect(result, contains('4800 recorded steps'));
      expect(engine.busy, isFalse);
    },
    skip: path == null
        ? 'Set TRAILHEAD_TEST_GGUF to a verified local Qwen3 model'
        : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
