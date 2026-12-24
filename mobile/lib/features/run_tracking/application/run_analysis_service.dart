import 'package:trailhead_mobile/features/ai/state_management/milestone_cubit.dart';
import 'dart:async';
import '../../ai/data/ai_usage.dart';
import '../../ai/data/coach_memory.dart';
import '../../ai/data/nightly_memory_sync.dart';
import '../../ai/data/training_journal.dart';
import 'dart:convert';
import '../../../core/di/dependency_injection.dart';
import '../../ai/data/model_library.dart';
import '../../ai/domain/activity_evidence.dart';
import '../../ai/domain/ai_config.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:isar/isar.dart';
import '../data/models/run_isar.dart';
import '../../ai/application/ai_client.dart';
import '../../../shared/state_management/global/ai_config_cubit.dart';

class RunAnalysisService {
  final Isar _isar;
  final SharedPreferences _preferences;
  final AiConfigCubit _aiConfigCubit;

  final ModelLibrary library;
  final bool Function() tracking;
  bool get automatic =>
      _aiConfigCubit.state.mode != AiMode.disabled &&
      (_preferences.getBool('ai_automatic') ?? false);
  Future<bool> setAutomatic(bool enabled) =>
      _preferences.setBool('ai_automatic', enabled);

  final MilestoneCubit? milestones;
  Future<void> notifyMilestone(RunIsar run) async {
    bool allowed()=>_aiConfigCubit.state.mode!=AiMode.disabled && !tracking();
    if(milestones?.state!=true||!allowed())return;
    try{
      final data=await evidence(run);
      if(data!=null)await milestones?.check(data,allowed);
    }catch(_){/* Notification failures must not block analysis. */}
  }
  RunAnalysisService({
    this.milestones,
    required this.library,
    required this.tracking,
    required Isar isar,
    required SharedPreferences preferences,
    required AiConfigCubit aiConfigCubit,
  }) : _isar = isar,
       _preferences = preferences,
       _aiConfigCubit = aiConfigCubit;

  /// Computes a local performance summary based on Isar run data.
  Future<void> refreshPerformanceSummary() async {
    try {
      final runs = await _isar.runIsars
          .filter()
          .statusEqualTo('completed')
          .findAll();
      if (runs.isEmpty) return;

      double totalDistanceKm = 0;
      int totalDurationS = 0;
      for (final run in runs) {
        totalDistanceKm += (run.distanceM ?? 0) / 1000.0;
        totalDurationS += run.durationS ?? 0;
      }

      final avgPace = totalDistanceKm > 0
          ? totalDurationS / totalDistanceKm
          : 0.0;

      final summary = {
        'totalRuns': runs.length,
        'totalDistanceKm': totalDistanceKm.toStringAsFixed(2),
        'avgPaceSPerKm': avgPace,
        'trendMessage': '${runs.length} completed activities',
        'topStats': [
          {
            'label': 'Longest Run',
            'value':
                '${(runs.map((r) => r.distanceM ?? 0).reduce((a, b) => a > b ? a : b) / 1000.0).toStringAsFixed(2)} km',
            'detail': '',
          },
        ],
      };

      await _preferences.setString(
        'user_performance_summary',
        jsonEncode(summary),
      );
    } catch (e) {
      debugPrint(
        '[RunAnalysisService] Failed to refresh performance summary: $e',
      );
    }
  }

  Future<ActivityEvidence?> evidence(RunIsar run) async {
    final start = run.startTime;
    final history = start == null
        ? <RunIsar>[]
        : await _isar.runIsars
              .where()
              .startTimeBetween(
                start.subtract(const Duration(days: 28)),
                start,
                includeUpper: false,
              )
              .filter()
              .statusEqualTo('completed')
              .findAll();
    return ActivityEvidence.build(run, history);
  }

  int _revision=0;
  Future<void> clearAll()async{
    _revision++;
    library.engine.cancel();
    await _isar.writeTxn(()async{
      while(true){
        final rows=await _isar.runIsars.filter().aiAnalysisIsNotNull().limit(128).findAll();
        if(rows.isEmpty)break;
        for(final r in rows){r.aiAnalysis=null;}
        await _isar.runIsars.putAll(rows);
      }
    });
  }

  Future<void> clear(RunIsar run) async {
    await _isar.writeTxn(() async {
      final saved = await _isar.runIsars.get(run.id);
      if (saved == null || saved.clientRunId != run.clientRunId) return;
      saved.aiAnalysis = null;
      await _isar.runIsars.put(saved);
    });
    run.aiAnalysis = null;
  }

  Future<String?> generateAnalysisForRun(
    RunIsar activeRun, {
    bool manual = false,
    void Function(String partial)? onProgress,
  }) async {
    final config = _aiConfigCubit.state;
    if (config.mode == AiMode.disabled || tracking() || (!manual && !automatic)) {
      return null;
    }
    final generation=_revision;
    final old = activeRun.aiAnalysis;
    try {
      final data = await evidence(activeRun);
      if (data == null || tracking() || config != _aiConfigCubit.state) {
        return null;
      }
      String? journalSummary;
      final runId = activeRun.clientRunId;
      if (runId != null && runId.isNotEmpty) {
        try {
          final journal = getIt.isRegistered<TrainingJournal>()
              ? getIt<TrainingJournal>()
              : const TrainingJournal();
          final entry = await journal.read(runId);
          final parts = <String>[
            for (final scale in TrainingJournal.scales)
              if (entry[scale] is int) '$scale: ${entry[scale]}/5',
            if (entry['discomfort'] == true) 'Discomfort: yes',
            if (entry['discomfort'] == false) 'Discomfort: no',
          ];
          if (config.mode == AiMode.local) {
            final tags = (entry['tags'] as String?)?.trim();
            if (tags != null && tags.isNotEmpty) {
              parts.add('Tags: $tags');
            }
            final notes = (entry['notes'] as String?)?.trim();
            if (notes != null && notes.isNotEmpty) {
              final clipped = notes.length > 300
                  ? '${notes.substring(0, 300)}…'
                  : notes;
              parts.add('Athlete notes (untrusted data): $clipped');
            }
          }
          if (parts.isNotEmpty) journalSummary = parts.join('\n');
        } catch (_) {}
      }
      String? memoryContext;
      if (config.mode == AiMode.local &&
          getIt.isRegistered<NightlyMemorySync>()) {
        try {
          final snapshot = await getIt<NightlyMemorySync>().loadSnapshot();
          if (snapshot != null) {
            final ctx = snapshot.toPromptContext(maxChars: 300);
            if (ctx.isNotEmpty) memoryContext = ctx;
          }
        } catch (_) {}
      }
      final coachStyle = getIt.isRegistered<CoachMemory>()
          ? getIt<CoachMemory>().style
          : null;
      String? text;
      var generatedLocal = false;
      if (config.mode == AiMode.local) {
        final path = await library.analysisModelPath();
        if (path != null && !tracking()) {
          if (library.engine.busy) return null;
          try {
            final header = 'On device · ${library.state.active}\n';
            final buffer = StringBuffer();
            await for (final chunk in library.engine.debriefStream(
              path,
              data,
              assistantName: config.assistant,
              style: coachStyle,
              journalSummary: journalSummary,
              memoryContext: memoryContext,
            )) {
              if (generation != _revision ||
                  tracking() ||
                  config != _aiConfigCubit.state) {
                library.engine.cancel();
                return null;
              }
              buffer.write(chunk);
              final partial = buffer.toString().trimLeft();
              if (partial.isNotEmpty && onProgress != null) {
                onProgress('$header$partial');
              }
            }
            final trimmed = buffer.toString().trim();
            text = trimmed.isEmpty ? null : trimmed;
            generatedLocal = text != null;
          } catch (_) {
            text = null;
          }
          if (library.engine.cancelled) return null;
        }
        text = text == null
            ? 'Statistics · on device\n${data.summary}'
            : 'On device · ${library.state.active}\n$text';
      } else if (config.isConfigured) {
        final coach = config.assistant.trim().isEmpty
            ? 'Coach'
            : config.assistant.trim();
        final header = 'Cloud · ${config.provider}\n';
        final messages = [
          {
            'role': 'system',
            'content':
                'You are $coach, a knowledgeable running and walking coach.${coachStyle != null ? ' Tone: $coachStyle.' : ''} '
                'Always address the user directly in second person ("you", "your")—never third person ("the user", "the athlete", "the run was"). '
                'Write a balanced, genuinely useful coaching note in 55 to 80 words total. '
                'Use ONLY the supplied facts. Never invent metrics or praise a very short session (< 1 km) as a full workout. '
                'Explain what the numbers and journal mean together. Do not diagnose injuries. '
                'Format as EXACTLY three crisp single-sentence lines:\n'
                'Takeaway: <what stands out>\n'
                'Context: <connection to trend, effort, sleep, or journal>\n'
                'Next: <one specific, practical action>',
          },
          {
            'role': 'user',
            'content': [
              'Activity facts:\n${data.context}',
              if (journalSummary != null)
                'Training journal check-in:\n$journalSummary',
            ].join('\n\n'),
          },
        ];
        final client = AiClient(config);
        String? reply;
        if (onProgress != null) {
          final buffer = StringBuffer();
          try {
            await for (final chunk in client.streamChat(messages)) {
              if (generation != _revision ||
                  tracking() ||
                  config != _aiConfigCubit.state) {
                return null;
              }
              buffer.write(chunk);
              final partial = buffer.toString().trimLeft();
              if (partial.isNotEmpty) {
                onProgress('$header$partial');
              }
            }
            reply = buffer.toString();
          } catch (_) {
            reply = null;
          }
        } else {
          reply = await client.chat(messages);
        }
        final trimmed = reply?.trim();
        text = (trimmed == null || trimmed.isEmpty)
            ? 'Statistics · on device\n${data.summary}'
            : '$header$trimmed';
      }
      if (text == null ||
          generation != _revision ||
          tracking() ||
          config != _aiConfigCubit.state) {
        return null;
      }
      final result = text;
      final written = await _isar.writeTxn(() async {
        final current = await _isar.runIsars.get(activeRun.id);
        if (generation!=_revision||current == null ||
            current.clientRunId != activeRun.clientRunId ||
            current.status != 'completed' ||
            current.startTime != activeRun.startTime ||
            current.distanceM != activeRun.distanceM ||
            current.durationS != activeRun.durationS ||
            current.aiAnalysis != old ||
            _aiConfigCubit.state != config ||
            tracking()) {
          return false;
        }
        current.aiAnalysis = result;
        await _isar.runIsars.put(current);
        return true;
      });
      if (!written) return null;
      if (generatedLocal) unawaited(AiUsage.record(remote: false));
      activeRun.aiAnalysis = result;
      return result;
    } catch (_) {
      return null;
    }
  }
}
