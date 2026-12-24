import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/data/model_library.dart';
import 'package:trailhead_mobile/features/ai/domain/activity_evidence.dart';
import 'package:trailhead_mobile/features/ai/domain/ai_config.dart';
import 'package:trailhead_mobile/features/ai/domain/ai_processing_mode.dart';
import 'package:trailhead_mobile/features/ai/domain/ai_provider.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';

class _FakeProvider implements AiProvider {
  _FakeProvider({
    required this.id,
    required this.isLocal,
    this.initResult = true,
    this.initThrows = false,
    this.errorEvent,
    this.throwOnGenerate = false,
    this.reply = 'fake-reply',
  });

  @override
  final String id;
  @override
  final bool isLocal;
  final bool initResult;
  final bool initThrows;
  final String? errorEvent;
  final bool throwOnGenerate;
  final String reply;

  int generateCalls = 0;
  int cancelCalls = 0;
  int disposeCalls = 0;

  @override
  Future<bool> initialize() async {
    if (initThrows) throw StateError('init failed');
    return initResult;
  }

  @override
  Stream<AiGenerationEvent> generate(AiGenerationRequest request) async* {
    generateCalls++;
    if (throwOnGenerate) throw StateError('stream boom');
    if (errorEvent != null) {
      yield AiGenerationEvent.error(
        error: errorEvent!,
        providerId: id,
        isLocal: isLocal,
      );
      return;
    }
    yield AiGenerationEvent.delta(
      delta: reply,
      providerId: id,
      isLocal: isLocal,
    );
    yield AiGenerationEvent.done(providerId: id, isLocal: isLocal);
  }

  @override
  Future<void> cancel(String requestId) async {
    cancelCalls++;
  }

  @override
  Future<void> dispose() async {
    disposeCalls++;
  }
}

ActivityEvidence _sampleEvidence() {
  final run = RunIsar()
    ..status = 'completed'
    ..activityType = 'run'
    ..distanceM = 5000
    ..durationS = 1500;
  return ActivityEvidence.build(run, const [])!;
}

void main() {
  group('AiProcessingMode conversions', () {
    test('flags and metadata match mode semantics', () {
      expect(AiProcessingMode.off.isLocal, false);
      expect(AiProcessingMode.off.isCloud, false);
      expect(AiProcessingMode.off.usesLlm, false);
      expect(AiProcessingMode.off.usesNetwork, false);

      expect(AiProcessingMode.essential.isLocal, true);
      expect(AiProcessingMode.essential.usesLlm, false);
      expect(AiProcessingMode.essential.usesNetwork, false);

      expect(AiProcessingMode.balanced.isLocal, true);
      expect(AiProcessingMode.balanced.usesLlm, true);
      expect(AiProcessingMode.balanced.usesNetwork, false);

      expect(AiProcessingMode.cloud.isCloud, true);
      expect(AiProcessingMode.cloud.usesLlm, true);
      expect(AiProcessingMode.cloud.usesNetwork, true);
    });

    test('round-trips AiMode and LocalPower safely', () {
      expect(AiProcessingMode.off.toAiMode(), AiMode.disabled);
      expect(AiProcessingMode.cloud.toAiMode(), AiMode.cloud);
      expect(AiProcessingMode.balanced.toAiMode(), AiMode.local);
      expect(AiProcessingMode.batterySaver.toLocalPower(), LocalPower.saver);
      expect(AiProcessingMode.balanced.toLocalPower(), LocalPower.balanced);
      expect(
        AiProcessingMode.performance.toLocalPower(),
        LocalPower.performance,
      );
      expect(AiProcessingMode.essential.toLocalPower(), isNull);
      expect(AiProcessingMode.fromAiMode(AiMode.local), AiProcessingMode.essential);
      expect(
        AiProcessingMode.fromAiMode(AiMode.local, power: LocalPower.performance),
        AiProcessingMode.performance,
      );
      expect(
        AiProcessingMode.fromStorage('unknown', fallback: AiProcessingMode.off),
        AiProcessingMode.off,
      );
    });
  });

  group('AiProviderRouter', () {
    final request = AiGenerationRequest(
      id: 'req-1',
      prompt: 'Summarize my run',
      evidence: _sampleEvidence(),
    );

    test('off mode returns error event and invokes no provider', () async {
      final local = _FakeProvider(id: 'local', isLocal: true);
      final cloud = _FakeProvider(id: 'cloud', isLocal: false);
      final router = AiProviderRouter(localProvider: local, cloudProvider: cloud);

      expect(router.selectProvider(AiProcessingMode.off), isNull);
      final events = await router.generate(AiProcessingMode.off, request).toList();
      expect(events.single.error, isNotNull);
      expect(local.generateCalls, 0);
      expect(cloud.generateCalls, 0);
    });

    test('essential mode uses deterministic offline provider', () async {
      final local = _FakeProvider(id: 'local', isLocal: true);
      final cloud = _FakeProvider(id: 'cloud', isLocal: false);
      final router = AiProviderRouter(localProvider: local, cloudProvider: cloud);

      final events = await router
          .generate(AiProcessingMode.essential, request)
          .toList();
      expect(events.first.providerId, 'deterministic');
      expect(events.first.isLocal, true);
      expect(events.first.delta, contains('5.00 km'));
      expect(events.last.done, true);
      expect(local.generateCalls, 0);
      expect(cloud.generateCalls, 0);
    });

    test('local mode falls back only to deterministic on failure, never cloud', () async {
      final local = _FakeProvider(
        id: 'local',
        isLocal: true,
        errorEvent: 'oom',
      );
      final cloud = _FakeProvider(id: 'cloud', isLocal: false);
      final router = AiProviderRouter(localProvider: local, cloudProvider: cloud);

      final events = await router
          .generate(AiProcessingMode.balanced, request)
          .toList();
      expect(local.generateCalls, 1);
      expect(cloud.generateCalls, 0);
      expect(events.first.providerId, 'deterministic');
      expect(events.first.isLocal, true);
      expect(events.last.done, true);
    });

    test('local mode falls back to deterministic when init fails or throws', () async {
      final localThrows = _FakeProvider(
        id: 'local',
        isLocal: true,
        initThrows: true,
      );
      final localFalse = _FakeProvider(
        id: 'local',
        isLocal: true,
        initResult: false,
      );
      final localStreamError = _FakeProvider(
        id: 'local',
        isLocal: true,
        throwOnGenerate: true,
      );
      final cloud = _FakeProvider(id: 'cloud', isLocal: false);

      for (final local in [localThrows, localFalse, localStreamError]) {
        final router = AiProviderRouter(
          localProvider: local,
          cloudProvider: cloud,
        );
        final events = await router
            .generate(AiProcessingMode.batterySaver, request)
            .toList();
        expect(events.first.providerId, 'deterministic');
        expect(events.last.done, true);
      }
      expect(cloud.generateCalls, 0);
    });

    test('local mode uses local provider when healthy', () async {
      final local = _FakeProvider(
        id: 'local',
        isLocal: true,
        reply: 'local-output',
      );
      final cloud = _FakeProvider(id: 'cloud', isLocal: false);
      final router = AiProviderRouter(localProvider: local, cloudProvider: cloud);

      final events = await router
          .generate(AiProcessingMode.performance, request)
          .toList();
      expect(events.first.providerId, 'local');
      expect(events.first.delta, 'local-output');
      expect(cloud.generateCalls, 0);
    });

    test('cloud mode uses only cloud provider and surfaces missing provider', () async {
      final local = _FakeProvider(id: 'local', isLocal: true);
      final router = AiProviderRouter(localProvider: local);

      final events = await router
          .generate(AiProcessingMode.cloud, request)
          .toList();
      expect(events.single.error, isNotNull);
      expect(events.single.isLocal, false);
      expect(local.generateCalls, 0);
    });

    test('cancel and dispose propagate to all providers', () async {
      final local = _FakeProvider(id: 'local', isLocal: true);
      final cloud = _FakeProvider(id: 'cloud', isLocal: false);
      final router = AiProviderRouter(localProvider: local, cloudProvider: cloud);

      await router.cancel('req-1');
      await router.dispose();
      expect(local.cancelCalls, 1);
      expect(cloud.cancelCalls, 1);
      expect(local.disposeCalls, 1);
      expect(cloud.disposeCalls, 1);
    });
  });
}
