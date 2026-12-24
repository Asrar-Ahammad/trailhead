import '../../run_tracking/application/run_format_utils.dart';
import 'chat_entity_coach_conversation.dart';
import 'chat_repository_coach_conversation.dart';

class ChatCoachConversation {
  const ChatCoachConversation(this._repository, {this.sessionValid});
  final bool Function()? sessionValid;

  final ChatRepository _repository;

  bool get isConfigured => _repository.isConfigured;

  Future<ChatMessage> buildContext({required bool useMiles}) async {
    final activities = await _repository.loadRecentActivities(limit: 10);
    const introduction =
        'You are a fitness coach for the Trailhead app. Keep responses concise and encouraging.';
    if (activities.isEmpty) {
      return (
        role: ChatRole.system,
        text:
            '$introduction Give general advice and encourage running or walking.',
      );
    }

    final prompt = StringBuffer(introduction)
      ..writeln()
      ..writeln(
        'You HAVE direct access to the athlete\'s ${activities.length} most recent saved Trailhead activities below. '
        'Never say you cannot access their personal data or activities. '
        'When asked to analyze, review, or show past activities, cite these exact dates, distances, times, and paces:',
      );
    final unit = RunFormatUtils.getUnitString(useMiles);
    for (final activity in activities) {
      final date =
          activity.startTime?.toIso8601String().split('T').first ??
          'Unknown date';
      final distance = RunFormatUtils.formatDistance(
        activity.distanceMeters,
        useMiles,
      );
      final duration = RunFormatUtils.formatDuration(activity.durationSeconds);
      final pace = RunFormatUtils.formatPace(
        activity.distanceMeters,
        activity.durationSeconds,
        useMiles,
      );
      prompt.writeln(
        '- $date: ${activity.type}, $distance $unit in $duration ($pace/$unit).',
      );
    }
    return (role: ChatRole.system, text: prompt.toString());
  }

  Stream<String> reply(List<ChatMessage> messages) async* {
    if (sessionValid?.call() == false) return;
    var hasReply = false;
    var length = 0;
    try {
      await for (final chunk in _repository.streamReply(messages)) {
        if (sessionValid?.call() == false) return;
        length += chunk.length;
        if (length > 16000) throw const FormatException('Response too long');
        if (!hasReply && chunk.trim().isEmpty) continue;
        hasReply = true;
        yield chunk;
      }
    } catch (_) {
      if (hasReply) rethrow;
    }
    if (hasReply || sessionValid?.call() == false) return;

    final fallback = (await _repository.loadReply(messages))?.trim();
    if (fallback != null &&
        fallback.isNotEmpty &&
        fallback.length <= 16000 &&
        sessionValid?.call() != false) {
      yield fallback;
    }
  }
}
