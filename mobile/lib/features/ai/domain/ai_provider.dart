import 'activity_evidence.dart';
import 'ai_processing_mode.dart';

/// Parameters passed to any [AiProvider] for a single generation call.
class AiGenerationRequest {
  final String id;
  final String prompt;
  final String? systemPrompt;
  final int maxTokens;
  final double temperature;
  final Duration timeout;
  final ActivityEvidence? evidence;

  const AiGenerationRequest({
    required this.id,
    required this.prompt,
    this.systemPrompt,
    this.maxTokens = 256,
    this.temperature = 0.2,
    this.timeout = const Duration(seconds: 30),
    this.evidence,
  });
}

/// Event emitted during a streamed [AiProvider.generate] call.
class AiGenerationEvent {
  final String? delta;
  final bool done;
  final String? error;
  final bool cancelled;
  final String providerId;
  final bool isLocal;

  const AiGenerationEvent({
    this.delta,
    this.done = false,
    this.error,
    this.cancelled = false,
    required this.providerId,
    required this.isLocal,
  });

  const AiGenerationEvent.delta({
    required String this.delta,
    required this.providerId,
    required this.isLocal,
  }) : done = false,
       error = null,
       cancelled = false;

  const AiGenerationEvent.done({
    required this.providerId,
    required this.isLocal,
  }) : delta = null,
       done = true,
       error = null,
       cancelled = false;

  const AiGenerationEvent.error({
    required String this.error,
    required this.providerId,
    required this.isLocal,
  }) : delta = null,
       done = true,
       cancelled = false;

  const AiGenerationEvent.cancelled({
    required this.providerId,
    required this.isLocal,
  }) : delta = null,
       done = true,
       error = null,
       cancelled = true;
}

/// Contract implemented by deterministic, local LLM, and cloud AI providers.
abstract interface class AiProvider {
  String get id;
  bool get isLocal;
  Future<bool> initialize();
  Stream<AiGenerationEvent> generate(AiGenerationRequest request);
  Future<void> cancel(String requestId);
  Future<void> dispose();
}

/// Offline, zero-network provider backed solely by verified [ActivityEvidence].
class DeterministicInsightProvider implements AiProvider {
  final Set<String> _cancelled = <String>{};

  @override
  String get id => 'deterministic';

  @override
  bool get isLocal => true;

  @override
  Future<bool> initialize() async => true;

  @override
  Stream<AiGenerationEvent> generate(AiGenerationRequest request) async* {
    if (_cancelled.remove(request.id)) {
      yield AiGenerationEvent.cancelled(providerId: id, isLocal: isLocal);
      return;
    }
    final summary = request.evidence?.summary.trim();
    final text = (summary != null && summary.isNotEmpty)
        ? summary
        : 'No verified activity data available for an offline summary.';
    yield AiGenerationEvent.delta(
      delta: text,
      providerId: id,
      isLocal: isLocal,
    );
    if (_cancelled.remove(request.id)) {
      yield AiGenerationEvent.cancelled(providerId: id, isLocal: isLocal);
      return;
    }
    yield AiGenerationEvent.done(providerId: id, isLocal: isLocal);
  }

  @override
  Future<void> cancel(String requestId) async {
    _cancelled.add(requestId);
  }

  @override
  Future<void> dispose() async {
    _cancelled.clear();
  }
}

/// Routes generation strictly by explicit [AiProcessingMode].
///
/// Safety guarantees:
/// - Never automatically falls back from a local mode to a cloud provider.
/// - Local LLM unavailability or failure falls back only to [deterministicProvider].
/// - Cloud mode uses only [cloudProvider] and surfaces errors explicitly.
class AiProviderRouter {
  final AiProvider? localProvider;
  final AiProvider? cloudProvider;
  final DeterministicInsightProvider deterministicProvider;

  AiProviderRouter({
    this.localProvider,
    this.cloudProvider,
    DeterministicInsightProvider? deterministicProvider,
  }) : deterministicProvider =
           deterministicProvider ?? DeterministicInsightProvider();

  /// Returns the primary provider mapped to [mode], or `null` when unavailable/off.
  AiProvider? selectProvider(AiProcessingMode mode) {
    switch (mode) {
      case AiProcessingMode.off:
        return null;
      case AiProcessingMode.essential:
        return deterministicProvider;
      case AiProcessingMode.batterySaver:
      case AiProcessingMode.balanced:
      case AiProcessingMode.performance:
        return localProvider ?? deterministicProvider;
      case AiProcessingMode.cloud:
        return cloudProvider;
    }
  }

  /// Generates events using the provider permitted by [mode].
  Stream<AiGenerationEvent> generate(
    AiProcessingMode mode,
    AiGenerationRequest request,
  ) async* {
    switch (mode) {
      case AiProcessingMode.off:
        yield const AiGenerationEvent.error(
          error: 'AI processing is turned off.',
          providerId: 'router',
          isLocal: true,
        );
      case AiProcessingMode.essential:
        yield* deterministicProvider.generate(request);
      case AiProcessingMode.batterySaver:
      case AiProcessingMode.balanced:
      case AiProcessingMode.performance:
        yield* _generateLocalWithFallback(request);
      case AiProcessingMode.cloud:
        yield* _generateCloud(request);
    }
  }

  Stream<AiGenerationEvent> _generateLocalWithFallback(
    AiGenerationRequest request,
  ) async* {
    final local = localProvider;
    if (local == null) {
      yield* deterministicProvider.generate(request);
      return;
    }
    final ready = await _safeInitialize(local);
    if (!ready) {
      yield* deterministicProvider.generate(request);
      return;
    }
    try {
      await for (final event in local.generate(request)) {
        if (event.error != null) {
          yield* deterministicProvider.generate(request);
          return;
        }
        yield event;
      }
    } catch (_) {
      yield* deterministicProvider.generate(request);
    }
  }

  Stream<AiGenerationEvent> _generateCloud(AiGenerationRequest request) async* {
    final cloud = cloudProvider;
    if (cloud == null) {
      yield const AiGenerationEvent.error(
        error: 'Cloud AI provider is not configured.',
        providerId: 'router',
        isLocal: false,
      );
      return;
    }
    final ready = await _safeInitialize(cloud);
    if (!ready) {
      yield AiGenerationEvent.error(
        error: 'Cloud AI provider could not be initialized.',
        providerId: cloud.id,
        isLocal: false,
      );
      return;
    }
    try {
      yield* cloud.generate(request);
    } catch (error) {
      yield AiGenerationEvent.error(
        error: error.toString(),
        providerId: cloud.id,
        isLocal: false,
      );
    }
  }

  Future<bool> _safeInitialize(AiProvider provider) async {
    try {
      return await provider.initialize();
    } catch (_) {
      return false;
    }
  }

  Future<void> cancel(String requestId) async {
    await deterministicProvider.cancel(requestId);
    await localProvider?.cancel(requestId);
    await cloudProvider?.cancel(requestId);
  }

  Future<void> dispose() async {
    await deterministicProvider.dispose();
    await localProvider?.dispose();
    await cloudProvider?.dispose();
  }
}
