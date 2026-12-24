import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/widgets.dart';
import 'package:llamadart/llamadart.dart';
import '../domain/activity_evidence.dart';

/// Only one model is resident, scoped to an explicit foreground request.
class LocalEngine with WidgetsBindingObserver {
  LlamaEngine? _active;
  LlamaEngine? _warmEngine;
  String? _warmKey;
  final ValueNotifier<String?> status = ValueNotifier<String?>(null);
  int threadLimit = 4;
  int contextSize = 2048;
  int loadMillis = 0;
  bool busy = false;
  bool cancelled = false;
  void cancel() {
    cancelled = true;
    _active?.cancelGeneration();
  }

  /// Safely disposes the warm resident chat engine when idle.
  Future<void> releaseWarm() async {
    if (busy) return;
    await _disposeWarmEngine();
  }

  Future<void> _disposeWarmEngine() async {
    final engine = _warmEngine;
    _warmEngine = null;
    _warmKey = null;
    await engine?.dispose();
  }

  @override
  void didHaveMemoryPressure() {
    cancel();
    unawaited(releaseWarm());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      cancel();
      unawaited(releaseWarm());
    }
  }

  Future<String?> analyze(String path, ActivityEvidence evidence) async {
    if (busy) return null;
    final binding = WidgetsBinding.instance;
    final lifecycle = binding.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      return null;
    }
    busy = true;
    cancelled = false;
    binding.addObserver(this);
    final timeout = Timer(const Duration(seconds: 60), cancel);
    try {
      await _disposeWarmEngine();
      final threads = _computeThreads();
      final load = Stopwatch()..start();
      final engine = await LlamaEngine.load(
        LlamaModel(ModelSource.path(path)),
        params: ModelParams(
          contextSize: contextSize,
          numberOfThreads: threads,
          numberOfThreadsBatch: threads,
          gpuLayers: 0,
        ),
      );
      loadMillis = load.elapsedMilliseconds;
      _active = engine;
      if (cancelled) return null;
      final maxId = evidence.facts.length - 1;
      final response = await engine
          .create(
            [
              const LlamaChatMessage.fromText(
                role: LlamaChatRole.system,
                text:
                    'Choose the most useful performance highlight and one reflection for this activity. Prefer a supported comparison when available. Return only JSON.',
              ),
              LlamaChatMessage.fromText(
                role: LlamaChatRole.user,
                text:
                    '${evidence.context}\nReflections: ${jsonEncode(ActivityEvidence.reflections)}\nReturn {"highlight":1,"reflection":0} with highlight chosen from fact indices 1 to $maxId and reflection from 0 to 2. /no_think',
              ),
            ],
            enableThinking: false,
            params: GenerationParams(
              maxTokens: 160,
              temp: 0.3,
              grammar:
                  'root ::= "{" [ ]* "\\"highlight\\"" [ ]* ":" [ ]* [1-$maxId] [ ]* "," [ ]* "\\"reflection\\"" [ ]* ":" [ ]* [0-2] [ ]* "}"',
            ),
          )
          .text();
      return cancelled ? null : evidence.validated(response);
    } finally {
      timeout.cancel();
      binding.removeObserver(this);
      try {
        await _active?.dispose();
      } finally {
        _active = null;
        busy = false;
      }
    }
  }

  int _computeThreads() => max(
    1,
    min(
      threadLimit,
      threadLimit > 4
          ? Platform.numberOfProcessors - 1
          : Platform.numberOfProcessors ~/ 2,
    ),
  );

  Future<LlamaEngine?> _acquireWarmEngine(String path) async {
    final threads = _computeThreads();
    final key = '$path|$contextSize|$threads';
    if (_warmEngine != null && _warmKey == key) {
      loadMillis = 0;
      _active = _warmEngine!;
      status.value = 'Thinking…';
      return _warmEngine!;
    }
    await _disposeWarmEngine();
    status.value = 'Loading model…';
    final load = Stopwatch()..start();
    final engine = await LlamaEngine.load(
      LlamaModel(ModelSource.path(path)),
      params: ModelParams(
        contextSize: contextSize,
        numberOfThreads: threads,
        numberOfThreadsBatch: threads,
        gpuLayers: 0,
      ),
    );
    loadMillis = load.elapsedMilliseconds;
    _warmEngine = engine;
    _warmKey = key;
    _active = engine;
    if (cancelled) return null;
    status.value = 'Thinking…';
    return engine;
  }

  /// Generates a concise 3-part coaching debrief grounded strictly in
  /// [evidence] and optional local journal/memory context, reusing the warm
  /// resident engine when available.
  Future<String?> debrief(
    String path,
    ActivityEvidence evidence, {
    String? assistantName,
    String? style,
    String? journalSummary,
    String? memoryContext,
    int maxTokens = 115,
    double temperature = 0.45,
  }) async {
    final buffer = StringBuffer();
    await for (final chunk in debriefStream(
      path,
      evidence,
      assistantName: assistantName,
      style: style,
      journalSummary: journalSummary,
      memoryContext: memoryContext,
      maxTokens: maxTokens,
      temperature: temperature,
    )) {
      buffer.write(chunk);
    }
    if (cancelled) return null;
    final cleaned = buffer.toString().trim();
    return cleaned.isEmpty ? null : cleaned;
  }

  /// Streams a concise 3-part coaching debrief using a compact facts prompt
  /// and reusing the warm resident engine so repeat analyses avoid cold loads.
  Stream<String> debriefStream(
    String path,
    ActivityEvidence evidence, {
    String? assistantName,
    String? style,
    String? journalSummary,
    String? memoryContext,
    int maxTokens = 115,
    double temperature = 0.45,
  }) async* {
    if (busy) return;
    final binding = WidgetsBinding.instance;
    final lifecycle = binding.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      return;
    }
    busy = true;
    cancelled = false;
    var failed = false;
    var completed = false;
    binding.addObserver(this);
    final timeout = Timer(const Duration(seconds: 75), cancel);
    try {
      final engine = await _acquireWarmEngine(path);
      if (engine == null || cancelled) return;

      final coach = (assistantName != null && assistantName.trim().isNotEmpty)
          ? assistantName.trim()
          : 'Coach';
      final systemParts = <String>[
        'You are $coach, a running and walking coach.',
        if (style != null && style.trim().isNotEmpty)
          'Tone: ${style.trim()}.',
        'Address the user in second person ("you", "your").',
        'Write 45 to 70 words total using ONLY supplied facts. Do not invent metrics or diagnose injuries.',
        'Format as EXACTLY three single-sentence lines:',
        'Takeaway: <what stands out>',
        'Context: <connection to trend, pacing, or journal>',
        'Next: <one practical action>',
      ];
      final userParts = <String>[
        'Facts:\n${evidence.summary}',
        if (journalSummary != null && journalSummary.trim().isNotEmpty)
          'Journal:\n${journalSummary.trim()}',
        if (memoryContext != null && memoryContext.trim().isNotEmpty)
          'Context:\n${memoryContext.trim()}',
        '3 crisp lines only. /no_think',
      ];

      final stream = engine
          .create(
            [
              LlamaChatMessage.fromText(
                role: LlamaChatRole.system,
                text: systemParts.join('\n'),
              ),
              LlamaChatMessage.fromText(
                role: LlamaChatRole.user,
                text: userParts.join('\n\n'),
              ),
            ],
            enableThinking: false,
            params: GenerationParams(
              maxTokens: maxTokens,
              temp: temperature,
            ),
          )
          .textDeltas();

      yield* _stripThinkStream(stream);
      completed = !cancelled;
    } catch (_) {
      failed = true;
      rethrow;
    } finally {
      timeout.cancel();
      binding.removeObserver(this);
      try {
        if (cancelled || failed || !completed) {
          _active?.cancelGeneration();
          await _disposeWarmEngine();
        }
      } finally {
        _active = null;
        busy = false;
        status.value = null;
      }
    }
  }

  /// Streams a foreground chat response from the active local GGUF model.
  ///
  /// Uses the same single-resident lifecycle, cancellation, memory-pressure,
  /// and foreground guards as [analyze]. Strips any leaked `<think>...</think>`
  /// tags even when thinking mode is disabled.
  Stream<String> chat(
    String path,
    List<({String role, String text})> messages, {
    String? systemPrompt,
    int maxTokens = 384,
    double temperature = 0.6,
    Duration timeoutDuration = const Duration(seconds: 90),
  }) async* {
    if (busy) return;
    final binding = WidgetsBinding.instance;
    final lifecycle = binding.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) {
      return;
    }
    busy = true;
    cancelled = false;
    var failed = false;
    var completed = false;
    binding.addObserver(this);
    final timeout = Timer(timeoutDuration, cancel);
    try {
      final engine = await _acquireWarmEngine(path);
      if (engine == null || cancelled) return;

      final promptMessages = <LlamaChatMessage>[
        if (systemPrompt != null && systemPrompt.trim().isNotEmpty)
          LlamaChatMessage.fromText(
            role: LlamaChatRole.system,
            text: systemPrompt.trim(),
          ),
        for (final message in messages)
          LlamaChatMessage.fromText(
            role: switch (message.role) {
              'system' => LlamaChatRole.system,
              'assistant' => LlamaChatRole.assistant,
              _ => LlamaChatRole.user,
            },
            text: message.text,
          ),
      ];

      final stream = engine
          .create(
            promptMessages,
            enableThinking: false,
            params: GenerationParams(
              maxTokens: maxTokens,
              temp: temperature,
            ),
          )
          .textDeltas();

      yield* _stripThinkStream(stream);
      completed = !cancelled;
    } catch (_) {
      failed = true;
      rethrow;
    } finally {
      timeout.cancel();
      binding.removeObserver(this);
      try {
        if (cancelled || failed || !completed) {
          _active?.cancelGeneration();
          await _disposeWarmEngine();
        }
      } finally {
        _active = null;
        busy = false;
        status.value = null;
      }
    }
  }

  Stream<String> _stripThinkStream(Stream<String> stream) async* {
    var pending = '';
    var inThink = false;
    var emittedAny = false;
    await for (final delta in stream) {
      if (cancelled) return;
      pending += delta;
      while (pending.isNotEmpty) {
        if (inThink) {
          final closeIdx = pending.toLowerCase().indexOf('</think>');
          if (closeIdx == -1) {
            if (pending.length > 8) {
              pending = pending.substring(pending.length - 8);
            }
            break;
          }
          pending = pending.substring(closeIdx + 8);
          inThink = false;
          continue;
        }
        final openIdx = pending.toLowerCase().indexOf('<think>');
        if (openIdx != -1) {
          final before = _cleanToken(pending.substring(0, openIdx));
          if (before.isNotEmpty) {
            final chunk = emittedAny ? before : before.trimLeft();
            if (chunk.isNotEmpty) {
              if (!emittedAny) status.value = 'Writing…';
              emittedAny = true;
              yield chunk;
            }
          }
          pending = pending.substring(openIdx + 7);
          inThink = true;
          continue;
        }
        final safeEnd = _safeFlushEnd(pending, '<think>');
        if (safeEnd == 0) break;
        final flush = _cleanToken(pending.substring(0, safeEnd));
        pending = pending.substring(safeEnd);
        if (flush.isNotEmpty) {
          final chunk = emittedAny ? flush : flush.trimLeft();
          if (chunk.isNotEmpty) {
            if (!emittedAny) status.value = 'Writing…';
            emittedAny = true;
            yield chunk;
          }
        }
      }
    }
    if (!cancelled && !inThink && pending.isNotEmpty) {
      final tail = _cleanToken(pending);
      final chunk = emittedAny ? tail : tail.trimLeft();
      if (chunk.isNotEmpty) {
        if (!emittedAny) status.value = 'Writing…';
        yield chunk;
      }
    }
  }

  static String _cleanToken(String text) => text
      .replaceAll(RegExp(r'</?think>', caseSensitive: false), '')
      .replaceAll('/no_think', '');

  static int _safeFlushEnd(String buffer, String tag) {
    final lower = buffer.toLowerCase();
    final maxCheck = min(buffer.length, tag.length - 1);
    for (var len = maxCheck; len > 0; len--) {
      if (tag.startsWith(lower.substring(lower.length - len))) {
        return buffer.length - len;
      }
    }
    return buffer.length;
  }
}
