String resolveQuestion(Iterable<String> turns) {
  String activity = '', period = '', intent = '', question = '';
  for (final text in turns) {
    question = text.trim().toLowerCase();
    final follow = RegExp(
      r'^(what about|how about|and|same for|now for)\b',
    ).hasMatch(question);
    if (!follow) {
      activity = '';
      period = '';
      intent = '';
    }
    if (question.contains('walk')) {
      activity = 'walk';
    } else if (question.contains('run')) {
      activity = 'run';
    } else if (activity.isNotEmpty) {
      question += ' $activity';
    }
    final when = RegExp(r'\b(last|this) (week|month)\b').firstMatch(question);
    final topic = RegExp(
      r'\b(longest|fastest|latest|recent|forecast|predict|compare|trend|shoes?|goals?|consisten(?:t|cy)|routes?)\b',
    ).firstMatch(question);
    if (when != null) {
      period = when[0]!;
      if (intent != 'compare') intent = '';
    } else if (topic != null ||
        question.contains('week') ||
        question.contains('month')) {
      period = '';
    } else if (period.isNotEmpty) {
      question += ' $period';
    }
    if (topic != null) {
      final matched = topic[0]!;
      intent = switch (matched) {
        'goals' => 'goal',
        'consistent' => 'consistency',
        'routes' => 'route',
        _ => matched,
      };
    } else if (intent.isNotEmpty) {
      question += ' $intent';
    }
  }
  return question;
}
