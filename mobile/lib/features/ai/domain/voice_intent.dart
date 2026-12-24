/// Deterministic live-workout voice command intents recognized offline.
enum LiveMetricIntent {
  currentPace,
  distance,
  remainingDistance,
  elapsedTime,
  averagePace,
  steps,
  lastSplit,
  repeatLast,
  muteCoaching,
  resumeCoaching,
  pauseWorkout,
  resumeWorkout,
  unknown,
}

/// Offline rule-based intent matcher requiring no language model.
class VoiceIntentRouter {
  const VoiceIntentRouter._();

  static LiveMetricIntent classify(String transcript) {
    final text = _normalize(transcript);
    if (text.isEmpty) return LiveMetricIntent.unknown;

    if (_matchesAny(text, const [
      'repeat that',
      'repeat last',
      'say that again',
      'say again',
      'pardon',
      'what did you say',
    ]) || text == 'repeat') {
      return LiveMetricIntent.repeatLast;
    }

    if (_matchesAny(text, const [
      'mute coaching',
      'mute voice',
      'be quiet',
      'stop talking',
      'turn off voice',
      'silence coach',
    ]) || text == 'mute' || text == 'quiet' || text == 'silence') {
      return LiveMetricIntent.muteCoaching;
    }

    if (_matchesAny(text, const [
      'resume coaching',
      'unmute coaching',
      'unmute voice',
      'turn on voice',
      'enable voice',
    ]) || text == 'unmute') {
      return LiveMetricIntent.resumeCoaching;
    }

    if (_matchesAny(text, const [
      'pause workout',
      'pause run',
      'pause walk',
      'pause tracking',
    ]) || text == 'pause') {
      return LiveMetricIntent.pauseWorkout;
    }

    if (_matchesAny(text, const [
      'resume workout',
      'resume run',
      'resume walk',
      'continue workout',
      'continue run',
    ]) || text == 'resume') {
      return LiveMetricIntent.resumeWorkout;
    }

    if (_matchesAny(text, const [
      'last split',
      'previous split',
      'split pace',
      'split time',
    ]) || _containsWord(text, 'split')) {
      return LiveMetricIntent.lastSplit;
    }

    if (_matchesAny(text, const [
      'remaining distance',
      'distance left',
      'how far left',
      'how much left',
      'left to go',
      'to go',
    ])) {
      return LiveMetricIntent.remainingDistance;
    }

    if (_matchesAny(text, const [
      'average pace',
      'avg pace',
      'overall pace',
      'mean pace',
    ])) {
      return LiveMetricIntent.averagePace;
    }

    if (_matchesAny(text, const [
      'current pace',
      'my pace',
      'what pace',
    ]) || _containsWord(text, 'pace')) {
      return LiveMetricIntent.currentPace;
    }

    if (_matchesAny(text, const [
      'how many steps',
      'step count',
      'my steps',
    ]) || _containsWord(text, 'steps') || _containsWord(text, 'cadence')) {
      return LiveMetricIntent.steps;
    }

    if (_matchesAny(text, const [
      'elapsed time',
      'how long',
      'total time',
      'time elapsed',
    ]) || _containsWord(text, 'time') || _containsWord(text, 'duration')) {
      return LiveMetricIntent.elapsedTime;
    }

    if (_matchesAny(text, const [
      'how far',
      'total distance',
      'my distance',
    ]) || _containsWord(text, 'distance') || _containsWord(text, 'kilometers') || _containsWord(text, 'kilometres')) {
      return LiveMetricIntent.distance;
    }

    return LiveMetricIntent.unknown;
  }

  static String _normalize(String input) => input
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool _matchesAny(String text, List<String> phrases) {
    for (final phrase in phrases) {
      if (text.contains(phrase)) return true;
    }
    return false;
  }

  static bool _containsWord(String text, String word) =>
      RegExp('\\b${RegExp.escape(word)}\\b').hasMatch(text);
}
