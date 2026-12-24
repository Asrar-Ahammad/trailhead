import '../domain/follow_up.dart';
import '../../ai/application/local_engine.dart';
import '../../ai/data/coach_memory.dart';
import '../../ai/data/model_library.dart';
import '../../ai/data/nightly_memory_sync.dart';
import '../../ai/domain/local_mcp_server.dart';
import '../../goals/domain/goals_repository_targets.dart';
import '../../goals/domain/goals_use_case_calculate_progress.dart';
import '../../ai/domain/ai_config.dart';
import '../../shoes/data/models/shoe_isar.dart';
import '../domain/history_answers.dart';
import 'package:isar/isar.dart';

import '../../../shared/state_management/global/ai_config_cubit.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../domain/chat_entity_coach_conversation.dart';
import '../domain/chat_repository_coach_conversation.dart';
import 'chat_request_model_coach_reply.dart';
import 'chat_service_coach_reply.dart';

class ChatRepositoryImplementation implements ChatRepository {
  const ChatRepositoryImplementation(
    this._isar,
    this._config,
    this._service,
    this.memory,
    this.goals,
    this.progress, {
    this.library,
    this.engine,
    this.nightlyMemory,
    this.mcpServer,
  });
  final CoachMemory memory;
  final GoalsRepository goals;
  final GoalProgressRepository progress;
  final ModelLibrary? library;
  final LocalEngine? engine;
  final NightlyMemorySync? nightlyMemory;
  final LocalMcpServer? mcpServer;

  final Isar _isar;
  final AiConfigCubit _config;
  final ChatCoachReplyService _service;

  @override
  bool get isConfigured => _config.state.canChat;

  @override
  Future<List<ChatActivity>> loadRecentActivities({required int limit}) async {
    if (!_config.state.canChat) return [];
    final runs = await _isar.runIsars
        .where()
        .filter()
        .statusEqualTo('completed')
        .sortByStartTimeDesc()
        .limit(limit)
        .findAll();
    return [
      for (final run in runs)
        (
          type: run.activityType ?? 'run',
          startTime: run.startTime,
          distanceMeters: run.distanceM ?? 0.0,
          durationSeconds: run.durationS ?? 0,
        ),
    ];
  }

  static const _historyKeywords = <String>[
    'activit',
    'history',
    'trend',
    'compar',
    'stat',
    'workout',
    'pace',
    'distance',
    'shoe',
    'longest',
    'fastest',
    'latest',
    'recent',
    'today',
    'yesterday',
    'just did',
    'just finished',
    'how did i do',
    'how was my',
    'my run',
    'my walk',
    'week',
    'month',
    'forecast',
    'predict',
    'improv',
    'consisten',
    'last 5',
    'last five',
  ];

  static final _standaloneClockPattern = RegExp(r'·\s*(\d{1,2}):(\d{2})\s*·');

  /// Converts standalone `· MM:SS ·` durations in verified DB facts to `· Xm Ys ·`
  /// so small local models don't misread minutes:seconds as hours:minutes,
  /// while leaving pace values like `13:34/km` untouched.
  static String _humanizePromptClock(String text) {
    return text.replaceAllMapped(_standaloneClockPattern, (match) {
      final minutes = int.parse(match.group(1)!);
      final seconds = int.parse(match.group(2)!);
      return '· ${minutes}m ${seconds.toString().padLeft(2, '0')}s ·';
    });
  }

  static const _historyFallbackPrefix = 'Try “Compare';

  static bool _needsHistoryLookup(String question) {
    final q = question.toLowerCase();
    return _historyKeywords.any(q.contains);
  }

  static String _formatGoalLabel(
    String period,
    String metric,
    double amount,
    double target,
    bool useMiles,
  ) {
    final completion = GoalCompletion(amount, target);
    if (metric == 'distance') {
      final factor = useMiles ? 0.621371 : 1.0;
      final unit = useMiles ? 'mi' : 'km';
      return '$period · ${(amount * factor).toStringAsFixed(1)} of ${(target * factor).toStringAsFixed(1)} $unit · ${completion.percent}%';
    }
    final unit = metric == 'duration' ? 'min' : 'steps';
    return '$period · ${amount.toStringAsFixed(1)} of ${target.toStringAsFixed(1)} $unit · ${completion.percent}%';
  }

  Future<String> _formatGoalsSummary() async {
    final targets = (await goals.load()).normalizeLegacyMonthlyGoal();
    final totals = await progress
        .watch((
          daily: targets.dailyGoalMetric,
          monthly: targets.monthlyGoalMetric,
        ))
        .first;
    final useMiles =
        memory.prefs.getBool('use_miles') ??
        memory.prefs.getBool('useMiles') ??
        false;
    return [
      _formatGoalLabel(
        'Today',
        targets.dailyGoalMetric,
        totals.dailyProgress,
        targets.dailyGoalTarget,
        useMiles,
      ),
      _formatGoalLabel(
        'This month',
        targets.monthlyGoalMetric,
        totals.monthlyProgress,
        targets.monthlyGoalTarget,
        useMiles,
      ),
    ].join('\n');
  }

  Future<(List<RunIsar>, Map<String, String>)> _loadHistoryData(
    String question,
    DateTime now,
  ) async {
    final period = question.contains('month')
        ? DateTime(now.year, now.month - 1)
        : question.contains('week')
        ? DateTime(now.year, now.month, now.day - 14)
        : DateTime(now.year - 2, now.month, now.day);
    final runs = await _isar.runIsars
        .where(sort: Sort.desc)
        .startTimeBetween(period, now)
        .filter()
        .statusEqualTo('completed')
        .limit(500)
        .findAll();
    final shoes = question.contains('shoe')
        ? await _isar.shoeIsars.where().findAll()
        : <ShoeIsar>[];
    final shoeNames = {
      for (final s in shoes)
        if (s.clientShoeId != null)
          s.clientShoeId!: s.name ?? 'Unnamed shoe',
    };
    return (runs, shoeNames);
  }

  static final _distanceQueryPattern = RegExp(r'\b(\d{1,3}(?:\.\d+)?)\s*k');

  static List<LocalMcpCall> _planMcpCalls(String question) {
    final q = question.toLowerCase();
    final typeArg = q.contains('walk')
        ? const <String, dynamic>{'type': 'walk'}
        : q.contains('run')
        ? const <String, dynamic>{'type': 'run'}
        : const <String, dynamic>{};
    final calls = <LocalMcpCall>[];
    if (q.contains('goal')) {
      calls.add(const LocalMcpCall(name: 'get_goal_progress'));
    }
    if (q.contains('forecast') || q.contains('predict')) {
      calls.add(LocalMcpCall(name: 'get_pace_forecast', arguments: typeArg));
    }
    if (q.contains('shoe')) {
      calls.add(LocalMcpCall(name: 'get_shoe_stats', arguments: typeArg));
    }
    if (q.contains('personal record') ||
        q.contains('record') ||
        q.contains('personal best') ||
        RegExp(r'\bpr\b').hasMatch(q)) {
      calls.add(const LocalMcpCall(name: 'get_personal_records'));
    }
    if (q.contains('month')) {
      calls.add(LocalMcpCall(name: 'get_monthly_stats', arguments: typeArg));
    } else if (q.contains('week') || q.contains('consisten')) {
      calls.add(LocalMcpCall(name: 'get_weekly_stats', arguments: typeArg));
    }
    if (q.contains('longest')) {
      calls.add(
        LocalMcpCall(
          name: 'get_longest_activities',
          arguments: {...typeArg, 'limit': 3},
        ),
      );
    }
    final hasSpecificDistance =
        _distanceQueryPattern.hasMatch(q) ||
        q.contains('five-kilometre') ||
        q.contains('ten kilometre');
    final wantsRecent =
        calls.isEmpty &&
        !hasSpecificDistance &&
        !q.contains('improv') &&
        !q.contains('trend') &&
        (q.contains('recent') ||
            q.contains('latest') ||
            q.contains('last 5') ||
            q.contains('last five') ||
            q.contains('last activity') ||
            q.contains('last run') ||
            q.contains('last walk') ||
            q.contains('today') ||
            q.contains('yesterday') ||
            q.contains('just did') ||
            q.contains('just finished') ||
            q.contains('new activity') ||
            q.contains('new run') ||
            q.contains('new walk') ||
            q.contains('how did i do') ||
            q.contains('how was my') ||
            q.contains('my run') ||
            q.contains('my walk') ||
            q.contains('history') ||
            q.contains('activit') ||
            q.contains('workout') ||
            q.contains('compar') ||
            q.contains('stat'));
    if (wantsRecent) {
      final wantsSingle =
          !(q.contains('compare') ||
              q.contains('last 5') ||
              q.contains('last five') ||
              q.contains('all') ||
              q.contains('history') ||
              q.contains('activities') ||
              q.contains('runs') ||
              q.contains('walks') ||
              q.contains('workouts')) &&
          (q.contains('recent') ||
              q.contains('latest') ||
              q.contains('last activity') ||
              q.contains('last run') ||
              q.contains('last walk') ||
              q.contains('just did') ||
              q.contains('just finished') ||
              q.contains('new activity') ||
              q.contains('new run') ||
              q.contains('new walk') ||
              q.contains('how did i do') ||
              q.contains('how was my') ||
              q.contains('today'));
      calls.add(
        LocalMcpCall(
          name: 'get_recent_activities',
          arguments: {...typeArg, 'limit': wantsSingle ? 1 : 5},
        ),
      );
    }
    return calls;
  }

  Future<String?> _fetchMcpFacts(String question) async {
    final server = mcpServer;
    if (server == null) return null;
    final calls = _planMcpCalls(question);
    if (calls.isEmpty) return null;
    final sections = <String>[];
    for (final call in calls) {
      if (!server.hasTool(call.name)) continue;
      final result = await server.call(call);
      if (result.ok && result.summary.trim().isNotEmpty) {
        sections.add(result.summary.trim());
      }
    }
    return sections.isEmpty ? null : sections.join('\n\n');
  }

  Future<String?> _fetchDatabaseFacts(String question) async {
    final mcpFacts = await _fetchMcpFacts(question);
    if (mcpFacts != null && mcpFacts.isNotEmpty) return mcpFacts;
    final q = question.toLowerCase();
    final wantsGoal = q.contains('goal');
    final wantsHistory = _needsHistoryLookup(q);
    if (!wantsGoal && !wantsHistory) return null;

    final sections = <String>[];
    if (wantsGoal) {
      sections.add(await _formatGoalsSummary());
    }
    if (wantsHistory) {
      final now = DateTime.now();
      final (runs, shoeNames) = await _loadHistoryData(q, now);
      final answer = HistoryAnswers.answer(
        question,
        runs,
        now,
        shoes: shoeNames,
      );
      if (!answer.startsWith(_historyFallbackPrefix)) {
        sections.add(answer);
      }
    }
    return sections.isEmpty ? null : sections.join('\n\n');
  }

  @override
  Stream<String> streamReply(List<ChatMessage> messages) async* {
    final config = _config.state;
    if (config.mode == AiMode.local) {
      final question = resolveQuestion(messages.where((m)=>m.role==ChatRole.user).map((m)=>m.text));
      final saved = await memory.recall(question);
      if (config != _config.state) return;
      if (saved != null) {
        yield saved;
        return;
      }
      final modelPath = (library != null && engine != null)
          ? await library!.chatModelPath()
          : null;
      if (config != _config.state) return;
      if (modelPath != null) {
        var snapshot = await nightlyMemory?.loadSnapshot();
        if (snapshot == null && nightlyMemory != null) {
          snapshot = await nightlyMemory!.refreshNow();
        }
        if (config != _config.state) return;
        final dbFacts = await _fetchDatabaseFacts(question);
        if (config != _config.state) return;
        final memoryContext =
            snapshot?.toPromptContext(maxChars: 240).trim() ?? '';
        final hasDbFacts = dbFacts != null && dbFacts.isNotEmpty;
        final promptFacts = hasDbFacts ? _humanizePromptClock(dbFacts) : '';
        final assistantName = config.assistant.trim().isEmpty
            ? 'Coach'
            : config.assistant.trim();
        final systemParts = <String>[
          'You are $assistantName, an offline running and walking coach inside the Trailhead app.',
          'Coaching style: ${memory.style}. Response length: ${memory.responseLength}.',
          'Always address the user in second person ("you", "your") — never say "my" or "the user".',
          'You HAVE direct access to the user\'s saved Trailhead activity data provided below. Never say you cannot access personal data or activities.',
          'Copy dates, distances, durations, and paces EXACTLY from the supplied facts — never merge dates, skip rows, or invent numbers.',
          'Durations formatted like "1m 34s" or "2m 23s" are minutes and seconds (never hours).',
          'Keep responses brief, natural, and helpful. Do not diagnose injuries or medical conditions.',
          if (!hasDbFacts)
            for (final message in messages)
              if (message.role == ChatRole.system &&
                  message.text.trim().isNotEmpty)
                message.text.trim(),
          if (!hasDbFacts && memoryContext.isNotEmpty) memoryContext,
          if (mcpServer != null) mcpServer!.toToolManifest(),
          if (mcpServer != null)
            'If you need any live user data not shown below (or want a different tool), reply with ONLY JSON like {"tool":"get_recent_activities","args":{"limit":5}}.',
          if (hasDbFacts)
            'Verified Trailhead database facts for this question:\n$promptFacts',
        ];
        final conversation = messages
            .where((m) => m.role != ChatRole.system && m.text.trim().isNotEmpty)
            .toList();
        final bounded = conversation.length > 8
            ? conversation.sublist(conversation.length - 8)
            : conversation;
        final engineMessages = [
          for (final message in bounded)
            (
              role: message.role == ChatRole.assistant ? 'assistant' : 'user',
              text: message.text,
            ),
        ];
        bool sessionChanged() =>
            config.mode != _config.state.mode ||
            config.provider != _config.state.provider ||
            config.model != _config.state.model;
        var yielded = false;
        try {
          final canBufferToolCall = mcpServer != null;
          var checkingToolCall = canBufferToolCall;
          final buffer = StringBuffer();
          await for (final chunk in engine!.chat(
            modelPath,
            engineMessages,
            systemPrompt: systemParts.join('\n'),
            temperature: hasDbFacts ? 0.2 : 0.45,
          )) {
            if (sessionChanged()) return;
            if (checkingToolCall) {
              buffer.write(chunk);
              final probe = buffer.toString().trimLeft();
              if (probe.isEmpty) continue;
              if (probe.startsWith('{') && buffer.length <= 512) {
                continue;
              }
              checkingToolCall = false;
              yielded = true;
              yield buffer.toString();
              buffer.clear();
              continue;
            }
            yielded = true;
            yield chunk;
          }
          if (checkingToolCall && buffer.isNotEmpty) {
            final raw = buffer.toString();
            final toolCall = LocalMcpServer.parseToolCall(raw);
            if (toolCall != null &&
                mcpServer != null &&
                mcpServer!.hasTool(toolCall.name)) {
              final result = await mcpServer!.call(toolCall);
              if (sessionChanged()) return;
              final toolFacts = _humanizePromptClock(result.summary);
              final followUpPrompt = [
                ...systemParts.where(
                  (line) => !line.startsWith('If you need any live user data'),
                ),
                'Answer the user directly using the verified facts below. Do not output JSON.',
                'Verified Trailhead database facts for this question:\n$toolFacts',
              ].join('\n');
              var followUpYielded = false;
              try {
                await for (final chunk in engine!.chat(
                  modelPath,
                  engineMessages,
                  systemPrompt: followUpPrompt,
                  temperature: 0.2,
                )) {
                  if (sessionChanged()) return;
                  followUpYielded = true;
                  yielded = true;
                  yield chunk;
                }
              } catch (_) {
                if (followUpYielded) rethrow;
              }
              if (!followUpYielded) {
                yielded = true;
                yield toolFacts;
              }
            } else {
              yielded = true;
              yield raw;
            }
          }
        } catch (_) {
          if (yielded) rethrow;
        }
        if (yielded) return;
      }
      if (question.contains('goal')) {
        yield await memory.personalize(await _formatGoalsSummary());
        return;
      }
      final now = DateTime.now();
      final (runs, shoeNames) = await _loadHistoryData(question, now);
      if (config != _config.state) return;
      yield await memory.personalize(
        HistoryAnswers.answer(
          question,
          runs,
          DateTime.now(),
          shoes: shoeNames,
        ),
      );
      return;
    }
    if (!config.isConfigured) return;
    yield* _service
        .streamReply(config, ChatReplyRequestModel(messages))
        .map((r) => r.text);
  }

  @override
  Future<String?> loadReply(List<ChatMessage> messages) async {
    if (!_config.state.isConfigured) return null;
    return (await _service.loadReply(
      _config.state,
      ChatReplyRequestModel(messages),
    ))?.text;
  }
}
