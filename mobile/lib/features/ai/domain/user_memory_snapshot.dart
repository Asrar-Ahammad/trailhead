/// Pure-Dart domain model for Trailhead's Nightly AI User Memory snapshot
/// and its local scheduling policy.
library;

class UserMemoryProfile {
  const UserMemoryProfile({
    this.preferredName,
    this.age,
    this.gender,
  });

  final String? preferredName;
  final int? age;
  final String? gender;

  Map<String, dynamic> toJson() => {
    if (preferredName != null) 'preferredName': preferredName,
    if (age != null) 'age': age,
    if (gender != null) 'gender': gender,
  };

  factory UserMemoryProfile.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const UserMemoryProfile();
    final name = _cleanString(json['preferredName']);
    final gender = _cleanString(json['gender']);
    final ageRaw = json['age'];
    final age = ageRaw is num && ageRaw.isFinite && ageRaw > 0
        ? ageRaw.round()
        : null;
    return UserMemoryProfile(preferredName: name, age: age, gender: gender);
  }
}

class UserMemoryLifetime {
  const UserMemoryLifetime({
    this.runCount = 0,
    this.walkCount = 0,
    this.runDistanceM = 0,
    this.walkDistanceM = 0,
    this.runDurationS = 0,
    this.walkDurationS = 0,
    this.longestRunM = 0,
    this.longestWalkM = 0,
    this.totalSteps = 0,
  });

  final int runCount;
  final int walkCount;
  final double runDistanceM;
  final double walkDistanceM;
  final int runDurationS;
  final int walkDurationS;
  final double longestRunM;
  final double longestWalkM;
  final int totalSteps;

  Map<String, dynamic> toJson() => {
    'runCount': runCount,
    'walkCount': walkCount,
    'runDistanceM': _finiteDouble(runDistanceM),
    'walkDistanceM': _finiteDouble(walkDistanceM),
    'runDurationS': runDurationS,
    'walkDurationS': walkDurationS,
    'longestRunM': _finiteDouble(longestRunM),
    'longestWalkM': _finiteDouble(longestWalkM),
    'totalSteps': totalSteps,
  };

  factory UserMemoryLifetime.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const UserMemoryLifetime();
    return UserMemoryLifetime(
      runCount: _safeInt(json['runCount']),
      walkCount: _safeInt(json['walkCount']),
      runDistanceM: _finiteDouble(json['runDistanceM']),
      walkDistanceM: _finiteDouble(json['walkDistanceM']),
      runDurationS: _safeInt(json['runDurationS']),
      walkDurationS: _safeInt(json['walkDurationS']),
      longestRunM: _finiteDouble(json['longestRunM']),
      longestWalkM: _finiteDouble(json['longestWalkM']),
      totalSteps: _safeInt(json['totalSteps']),
    );
  }
}

class UserMemoryWindow {
  const UserMemoryWindow({
    this.runCount = 0,
    this.walkCount = 0,
    this.runDistanceM = 0,
    this.walkDistanceM = 0,
    this.avgRunPaceSPerKm,
  });

  final int runCount;
  final int walkCount;
  final double runDistanceM;
  final double walkDistanceM;
  final double? avgRunPaceSPerKm;

  Map<String, dynamic> toJson() => {
    'runCount': runCount,
    'walkCount': walkCount,
    'runDistanceM': _finiteDouble(runDistanceM),
    'walkDistanceM': _finiteDouble(walkDistanceM),
    if (_nullablePositiveFinite(avgRunPaceSPerKm) != null)
      'avgRunPaceSPerKm': _nullablePositiveFinite(avgRunPaceSPerKm),
  };

  factory UserMemoryWindow.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const UserMemoryWindow();
    return UserMemoryWindow(
      runCount: _safeInt(json['runCount']),
      walkCount: _safeInt(json['walkCount']),
      runDistanceM: _finiteDouble(json['runDistanceM']),
      walkDistanceM: _finiteDouble(json['walkDistanceM']),
      avgRunPaceSPerKm: _nullablePositiveFinite(json['avgRunPaceSPerKm']),
    );
  }
}

class UserMemoryJournalSummary {
  const UserMemoryJournalSummary({
    this.entryCount = 0,
    this.avgEffort,
    this.avgEnergy,
    this.avgMood,
    this.avgSleep,
    this.avgSatisfaction,
    this.discomfortCount = 0,
  });

  final int entryCount;
  final double? avgEffort;
  final double? avgEnergy;
  final double? avgMood;
  final double? avgSleep;
  final double? avgSatisfaction;
  final int discomfortCount;

  Map<String, dynamic> toJson() => {
    'entryCount': entryCount,
    if (_nullablePositiveFinite(avgEffort) != null)
      'avgEffort': _nullablePositiveFinite(avgEffort),
    if (_nullablePositiveFinite(avgEnergy) != null)
      'avgEnergy': _nullablePositiveFinite(avgEnergy),
    if (_nullablePositiveFinite(avgMood) != null)
      'avgMood': _nullablePositiveFinite(avgMood),
    if (_nullablePositiveFinite(avgSleep) != null)
      'avgSleep': _nullablePositiveFinite(avgSleep),
    if (_nullablePositiveFinite(avgSatisfaction) != null)
      'avgSatisfaction': _nullablePositiveFinite(avgSatisfaction),
    'discomfortCount': discomfortCount,
  };

  factory UserMemoryJournalSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const UserMemoryJournalSummary();
    return UserMemoryJournalSummary(
      entryCount: _safeInt(json['entryCount']),
      avgEffort: _nullablePositiveFinite(json['avgEffort']),
      avgEnergy: _nullablePositiveFinite(json['avgEnergy']),
      avgMood: _nullablePositiveFinite(json['avgMood']),
      avgSleep: _nullablePositiveFinite(json['avgSleep']),
      avgSatisfaction: _nullablePositiveFinite(json['avgSatisfaction']),
      discomfortCount: _safeInt(json['discomfortCount']),
    );
  }
}

class UserMemorySnapshot {
  UserMemorySnapshot({
    this.schemaVersion = currentSchemaVersion,
    required this.dateKey,
    required this.updatedAt,
    this.source = defaultSource,
    String distanceUnit = 'km',
    this.profile = const UserMemoryProfile(),
    this.lifetime = const UserMemoryLifetime(),
    this.recent7d = const UserMemoryWindow(),
    this.recent28d = const UserMemoryWindow(),
    List<String> personalRecords = const [],
    List<String> goals = const [],
    List<String> shoes = const [],
    this.trainingPlan,
    this.journalSummary = const UserMemoryJournalSummary(),
    List<String> recentActivities = const [],
    Map<String, String> explicitNotes = const {},
  }) : distanceUnit = distanceUnit == 'mi' ? 'mi' : 'km',
       personalRecords = List.unmodifiable(
         _sanitizeList(personalRecords, maxPersonalRecords),
       ),
       goals = List.unmodifiable(_sanitizeList(goals, maxGoals)),
       shoes = List.unmodifiable(_sanitizeList(shoes, maxShoes)),
       recentActivities = List.unmodifiable(
         _sanitizeList(recentActivities, maxRecentActivities),
       ),
       explicitNotes = Map.unmodifiable(_sanitizeNotes(explicitNotes));

  static const int currentSchemaVersion = 2;
  static const String defaultSource = 'nightly_local_sync';
  static const int maxPersonalRecords = 12;
  static const int maxGoals = 8;
  static const int maxShoes = 6;
  static const int maxRecentActivities = 10;

  final int schemaVersion;
  final String dateKey;
  final String updatedAt;
  final String source;
  final String distanceUnit;
  final UserMemoryProfile profile;
  final UserMemoryLifetime lifetime;
  final UserMemoryWindow recent7d;
  final UserMemoryWindow recent28d;
  final List<String> personalRecords;
  final List<String> goals;
  final List<String> shoes;
  final String? trainingPlan;
  final UserMemoryJournalSummary journalSummary;
  final List<String> recentActivities;
  final Map<String, String> explicitNotes;

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'dateKey': dateKey,
    'updatedAt': updatedAt,
    'source': source,
    'distanceUnit': distanceUnit,
    'profile': profile.toJson(),
    'lifetime': lifetime.toJson(),
    'recent7d': recent7d.toJson(),
    'recent28d': recent28d.toJson(),
    'personalRecords': personalRecords,
    'goals': goals,
    'shoes': shoes,
    if (trainingPlan != null) 'trainingPlan': trainingPlan,
    'journalSummary': journalSummary.toJson(),
    'recentActivities': recentActivities,
    'explicitNotes': explicitNotes,
  };

  factory UserMemorySnapshot.fromJson(Map<String, dynamic> json) {
    final unit = json['distanceUnit'] == 'mi' ? 'mi' : 'km';
    final versionRaw = json['schemaVersion'];
    final schemaVersion = versionRaw is int && versionRaw > 0
        ? versionRaw
        : currentSchemaVersion;
    final rawDateKey = _cleanString(json['dateKey']);
    final rawUpdatedAt = _cleanString(json['updatedAt']);
    final nowUtc = DateTime.now().toUtc();
    return UserMemorySnapshot(
      schemaVersion: schemaVersion,
      dateKey: rawDateKey ?? _dateKeyFor(nowUtc.toLocal()),
      updatedAt: rawUpdatedAt ?? nowUtc.toIso8601String(),
      source: _cleanString(json['source']) ?? defaultSource,
      distanceUnit: unit,
      profile: UserMemoryProfile.fromJson(_asMap(json['profile'])),
      lifetime: UserMemoryLifetime.fromJson(_asMap(json['lifetime'])),
      recent7d: UserMemoryWindow.fromJson(_asMap(json['recent7d'])),
      recent28d: UserMemoryWindow.fromJson(_asMap(json['recent28d'])),
      personalRecords: _asStringList(json['personalRecords']),
      goals: _asStringList(json['goals']),
      shoes: _asStringList(json['shoes']),
      trainingPlan: _cleanString(json['trainingPlan']),
      journalSummary: UserMemoryJournalSummary.fromJson(
        _asMap(json['journalSummary']),
      ),
      recentActivities: _asStringList(json['recentActivities']),
      explicitNotes: _asStringMap(json['explicitNotes']),
    );
  }

  /// Compact, factual summary safe for inclusion in a local LLM system prompt.
  /// Never outputs `NaN` or `Infinity`, and always respects [maxChars].
  String toPromptContext({int maxChars = 1800}) {
    if (maxChars <= 0) return '';
    final lines = <String>[
      'USER MEMORY (synced $dateKey, unit: $distanceUnit):',
    ];

    final profileParts = <String>[
      if (profile.preferredName != null) 'name: ${profile.preferredName}',
      if (profile.age != null) 'age: ${profile.age}',
      if (profile.gender != null) 'gender: ${profile.gender}',
    ];
    if (profileParts.isNotEmpty) {
      lines.add('Profile: ${profileParts.join(', ')}');
    }

    lines.add(
      'Lifetime: ${lifetime.runCount} runs (${_formatDist(lifetime.runDistanceM, distanceUnit)}, '
      '${_formatDuration(lifetime.runDurationS)}, longest ${_formatDist(lifetime.longestRunM, distanceUnit)}), '
      '${lifetime.walkCount} walks (${_formatDist(lifetime.walkDistanceM, distanceUnit)}, '
      '${_formatDuration(lifetime.walkDurationS)}, longest ${_formatDist(lifetime.longestWalkM, distanceUnit)}), '
      '${lifetime.totalSteps} steps',
    );

    lines.add('Last 7d: ${_formatWindow(recent7d, distanceUnit)}');
    lines.add('Last 28d: ${_formatWindow(recent28d, distanceUnit)}');

    if (personalRecords.isNotEmpty) {
      lines.add('PRs: ${personalRecords.join('; ')}');
    }
    if (goals.isNotEmpty) {
      lines.add('Goals: ${goals.join('; ')}');
    }
    if (shoes.isNotEmpty) {
      lines.add('Shoes: ${shoes.join('; ')}');
    }
    if (trainingPlan != null && trainingPlan!.trim().isNotEmpty) {
      lines.add('Plan: ${trainingPlan!.trim()}');
    }
    if (journalSummary.entryCount > 0) {
      final metrics = <String>[
        '${journalSummary.entryCount} entries',
        if (_nullablePositiveFinite(journalSummary.avgEffort) != null)
          'effort ${journalSummary.avgEffort!.toStringAsFixed(1)}/5',
        if (_nullablePositiveFinite(journalSummary.avgEnergy) != null)
          'energy ${journalSummary.avgEnergy!.toStringAsFixed(1)}/5',
        if (_nullablePositiveFinite(journalSummary.avgMood) != null)
          'mood ${journalSummary.avgMood!.toStringAsFixed(1)}/5',
        if (_nullablePositiveFinite(journalSummary.avgSleep) != null)
          'sleep ${journalSummary.avgSleep!.toStringAsFixed(1)}/5',
        if (_nullablePositiveFinite(journalSummary.avgSatisfaction) != null)
          'satisfaction ${journalSummary.avgSatisfaction!.toStringAsFixed(1)}/5',
        if (journalSummary.discomfortCount > 0)
          'discomfort ${journalSummary.discomfortCount}',
      ];
      lines.add('Journal: ${metrics.join(', ')}');
    }
    if (explicitNotes.isNotEmpty) {
      lines.add('User notes:');
      for (final entry in explicitNotes.entries) {
        lines.add('- ${entry.key}: ${entry.value}');
      }
    }
    if (recentActivities.isNotEmpty) {
      lines.add('Recent activities:');
      for (final activity in recentActivities) {
        lines.add('- $activity');
      }
    }

    final text = lines
        .join('\n')
        .replaceAll('NaN', '0')
        .replaceAll('Infinity', '0');

    if (text.length <= maxChars) return text;
    if (maxChars <= 3) return text.substring(0, maxChars);

    // Prefer truncating at a line boundary so lines remain readable.
    final cutoff = maxChars - 3;
    final lastNewline = text.lastIndexOf('\n', cutoff);
    if (lastNewline >= (cutoff * 0.5).floor()) {
      return '${text.substring(0, lastNewline)}\n...';
    }
    return '${text.substring(0, cutoff)}...';
  }

  static String _formatWindow(UserMemoryWindow w, String unit) {
    final pace = _nullablePositiveFinite(w.avgRunPaceSPerKm);
    final pacePart = pace != null
        ? ', avg run pace ${_formatPace(pace, unit)}'
        : '';
    return '${w.runCount} runs (${_formatDist(w.runDistanceM, unit)}), '
        '${w.walkCount} walks (${_formatDist(w.walkDistanceM, unit)})$pacePart';
  }

  static String _formatDist(double meters, String unit) {
    final safeM = _finiteDouble(meters);
    if (unit == 'mi') {
      return '${(safeM / 1609.344).toStringAsFixed(1)} mi';
    }
    return '${(safeM / 1000.0).toStringAsFixed(1)} km';
  }

  static String _formatDuration(int totalSeconds) {
    final s = totalSeconds < 0 ? 0 : totalSeconds;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  static String _formatPace(double secPerKm, String unit) {
    final safe = _finiteDouble(secPerKm);
    if (safe <= 0) return '--';
    final perUnit = unit == 'mi' ? safe * 1.609344 : safe;
    final rounded = perUnit.round();
    final min = rounded ~/ 60;
    final sec = (rounded % 60).toString().padLeft(2, '0');
    return '$min:$sec/$unit';
  }
}

String _dateKeyFor(DateTime local) {
  final d = local.toLocal();
  final y = d.year.toString().padLeft(4, '0');
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '$y-$m-$day';
}

double _finiteDouble(Object? raw) {
  if (raw is num && raw.isFinite && raw >= 0) return raw.toDouble();
  return 0.0;
}

double? _nullablePositiveFinite(Object? raw) {
  if (raw is num && raw.isFinite && raw > 0) return raw.toDouble();
  return null;
}

int _safeInt(Object? raw) {
  if (raw is num && raw.isFinite && raw >= 0) return raw.round();
  return 0;
}

String? _cleanString(Object? raw) {
  if (raw is! String) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

Map<String, dynamic>? _asMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) return Map<String, dynamic>.from(raw);
  return null;
}

List<String> _asStringList(Object? raw) {
  if (raw is! List) return const [];
  return raw.whereType<String>().toList();
}

Map<String, String> _asStringMap(Object? raw) {
  if (raw is! Map) return const {};
  final out = <String, String>{};
  for (final entry in raw.entries) {
    final k = entry.key;
    final v = entry.value;
    if (k is String && v is String) {
      out[k] = v;
    }
  }
  return out;
}

List<String> _sanitizeList(List<String> items, int maxItems) {
  final out = <String>[];
  for (final item in items) {
    final clean = item.trim();
    if (clean.isEmpty) continue;
    out.add(clean);
    if (out.length >= maxItems) break;
  }
  return out;
}

Map<String, String> _sanitizeNotes(Map<String, String> notes) {
  final out = <String, String>{};
  for (final entry in notes.entries) {
    final k = entry.key.trim();
    final v = entry.value.trim();
    if (k.isEmpty || v.isEmpty) continue;
    out[k] = v;
  }
  return out;
}
