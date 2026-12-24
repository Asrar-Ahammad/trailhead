DateTime day(DateTime d, [int offset = 0]) =>
    DateTime(d.year, d.month, d.day + offset);
String dayKey(DateTime d) => day(d).toIso8601String().split('T').first;

class TrainingPlan {
  static const goals = [
    'Start walking',
    'General fitness',
    'Start running',
    '5 km',
    '10 km',
    'Half marathon',
    'Marathon',
    'Custom distance',
  ];
  final String goal, activity, experience;
  final int minutes;
  final DateTime target;
  final bool paused;
  final Map<String, bool> sessions;
  TrainingPlan._(
    this.goal,
    this.activity,
    this.experience,
    this.minutes,
    this.target,
    this.paused,
    Map<String, bool> dates,
  ) : sessions = Map.unmodifiable(dates);

  factory TrainingPlan.create({
    required String goal,
    required String activity,
    required String experience,
    required int minutes,
    required DateTime start,
    required DateTime target,
    required Set<int> weekdays,
  }) {
    if (minutes < 1 ||
        minutes > 1440 ||
        day(target).isAfter(day(start, 366)) ||
        weekdays.isEmpty) {
      throw ArgumentError('Check duration and dates');
    }
    final dates = <String, bool>{};
    for (var d = day(start); !d.isAfter(day(target)); d = day(d, 1)) {
      if (weekdays.contains(d.weekday)) dates[dayKey(d)] = false;
    }
    if (dates.isEmpty) {
      throw ArgumentError('Select a training day before the deadline');
    }
    return TrainingPlan._(
      goal,
      activity,
      experience,
      minutes,
      day(target),
      false,
      dates,
    );
  }
  TrainingPlan revise({bool? paused, int? minutes, Map<String, bool>? dates}) {
    if (minutes != null && (minutes < 1 || minutes > 1440)) {
      throw ArgumentError('Invalid minutes');
    }
    return TrainingPlan._(
      goal,
      activity,
      experience,
      minutes ?? this.minutes,
      target,
      paused ?? this.paused,
      dates ?? sessions,
    );
  }

  TrainingPlan change(String key, DateTime now, {DateTime? moveTo}) {
    if (paused || !sessions.containsKey(key)) {
      throw StateError('Unavailable session');
    }
    final dates = Map.of(sessions);
    if (moveTo == null) {
      if (DateTime.parse(key).isAfter(day(now))) {
        throw StateError('Future session');
      }
      dates[key] = !dates[key]!;
    } else {
      if (dates[key]! ||
          day(moveTo).isBefore(day(now)) ||
          day(moveTo).isAfter(target) ||
          dates.containsKey(dayKey(moveTo))) {
        throw ArgumentError('Choose an available rest day');
      }
      dates.remove(key);
      dates[dayKey(moveTo)] = false;
    }
    return revise(dates: dates);
  }

  Map<String, dynamic> toJson() => {
    'goal': goal,
    'activity': activity,
    'experience': experience,
    'minutes': minutes,
    'target': dayKey(target),
    'paused': paused,
    'sessions': sessions,
  };
  factory TrainingPlan.fromJson(Map<String, dynamic> data) => TrainingPlan._(
    data['goal'],
    data['activity'],
    data['experience'],
    data['minutes'],
    DateTime.parse(data['target']),
    data['paused'],
    Map<String, bool>.from(data['sessions']),
  );
}
