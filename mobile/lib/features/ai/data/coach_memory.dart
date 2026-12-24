import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Explicit notes only. A category owns one current, user-approved value.
class CoachMemory {
  CoachMemory(this.prefs, {FlutterSecureStorage? vault})
    : vault = vault ?? const FlutterSecureStorage();
  final SharedPreferences prefs;
  final FlutterSecureStorage vault;
  static const categories = [
    'Preferred name',
    'Assistant identity',
    'Fitness preferences',
    'Fitness goals',
    'Training availability',
    'Coaching preferences',
    'Performance notes',
    'Personal constraints',
    'Conversation notes',
    'Journal observations',
  ];
  static const styles = [
    'Professional',
    'Friendly',
    'Motivational',
    'Minimal',
    'Analytical',
    'Direct',
  ];
  static const responseLengths = ['concise', 'balanced', 'detailed'];
  static const _responseLengthKey = 'trailhead.memory.v1.response_length';

  bool get enabled => prefs.getBool('ai_memory_enabled') ?? false;
  bool allowed(int id) =>
      enabled && (prefs.getBool('ai_memory_allowed_$id') ?? false);
  String get style => prefs.getString('ai_personality') ?? styles.first;
  String get responseLength {
    final stored = prefs.getString(_responseLengthKey);
    return responseLengths.contains(stored) ? stored! : 'balanced';
  }

  Future<void> setResponseLength(String value) async {
    final normalized = value.trim().toLowerCase();
    if (!responseLengths.contains(normalized)) {
      throw ArgumentError.value(
        value,
        'value',
        'Must be one of: ${responseLengths.join(', ')}',
      );
    }
    await prefs.setString(_responseLengthKey, normalized);
    await vault.write(key: _responseLengthKey, value: normalized);
  }

  Future<String> loadResponseLength() async {
    final stored = (await vault.read(key: _responseLengthKey))
        ?.trim()
        .toLowerCase();
    if (stored != null && responseLengths.contains(stored)) {
      await prefs.setString(_responseLengthKey, stored);
      return stored;
    }
    return responseLength;
  }

  String key(int id) => 'trailhead.memory.v1.$id';
  Future<void> enable(bool value) async {
    await prefs.setBool('ai_memory_enabled', value);
  }

  Future<void> allow(int id, bool value) async {
    await prefs.setBool('ai_memory_allowed_$id', value);
  }

  Future<Map<String, dynamic>?> read(int id, {DateTime? at}) async {
    final raw = await vault.read(key: key(id));
    if (raw == null) return null;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final until = data['expiresAt'] as String?;
    if (until != null && !DateTime.parse(until).isAfter(at ?? DateTime.now())) {
      await remove(id);
      return null;
    }
    return data;
  }

  Future<void> save(int id, String value, {DateTime? expiresAt}) async {
    final input = value.trim();
    if (!allowed(id) ||
        id < 0 ||
        id >= categories.length ||
        input.isEmpty ||
        input.length > 300 ||
        RegExp(
          r'api[ _-]?key|password|bearer |sk-|AIza|[a-zA-Z0-9_=-]{28,}',
          caseSensitive: false,
        ).hasMatch(input)) {
      throw const FormatException(
        'Use a short note without passwords, tokens or keys.',
      );
    }
    final now = DateTime.now().toUtc().toIso8601String();
    final existing = await read(id);
    await vault.write(
      key: key(id),
      value: jsonEncode({
        'category': categories[id],
        'source': 'explicit_user_entry',
        'userApproved': true,
        'value': input,
        'createdAt': existing?['createdAt'] ?? now,
        'updatedAt': now,
        'expiresAt': expiresAt?.toUtc().toIso8601String(),
      }),
    );
  }

  Future<void> remove(int id) => vault.delete(key: key(id));
  Future<void> clear() async {
    await enable(false);
    await prefs.remove(_responseLengthKey);
    await vault.delete(key: _responseLengthKey);
    for (var i = 0; i < categories.length; i++) {
      await allow(i, false);
      await remove(i);
    }
  }

  Future<String?> recall(String question) async {
    final q = question.toLowerCase();
    if (!q.contains('what do you remember') &&
        !q.contains('my saved ') &&
        !q.contains('my stored ')) {
      return null;
    }
    final entries = <String>[];
    for (var id = 0; id < categories.length; id++) {
      if (!allowed(id)) continue;
      final category = categories[id];
      if (!q.contains('what do you remember') &&
          !category.toLowerCase().split(' ').any((word) => q.contains(word))) {
        continue;
      }
      final item = await read(id);
      if (item?['userApproved'] != true || !allowed(id)) continue;
      final value = item!['value'] as String;
      entries.add(
        '$category · ${value.replaceAll(RegExp(r'[\[\]()<>*_~`#]'), '')}',
      );
    }
    if (entries.isEmpty || !enabled) {
      return 'No matching memories are enabled. Review Coaching style and memory in settings.';
    }
    return ['Saved by you on this device', ...entries].join('\n\n');
  }

  Future<String> personalize(String response, {String? assistantName}) async {
    final prefix = switch (style) {
      'Friendly' => 'Here’s what I found.',
      'Motivational' => 'Take a moment to review your progress.',
      'Analytical' => 'Based on your recorded activities',
      'Direct' => 'Results',
      'Minimal' => '',
      _ => '',
    };
    String? name;
    if (allowed(0) && style != 'Minimal') {
      try {
        name = (await read(0))?['value'] as String?;
      } catch (_) {
        name = null;
      }
    }
    final sanitizedAssistant = assistantName
        ?.replaceAll(RegExp(r"[^a-zA-Z0-9 .'-]"), '')
        .trim();
    final assistantHeader =
        (sanitizedAssistant != null &&
            sanitizedAssistant.isNotEmpty &&
            style != 'Minimal')
        ? '$sanitizedAssistant:'
        : null;
    final lines = [
      if (name != null && name.isNotEmpty)
        'Hello, ${name.replaceAll(RegExp(r"[^a-zA-Z0-9 .'-]"), "")}.',
      ?assistantHeader,
      if (prefix.isNotEmpty) prefix,
      response,
    ];
    return lines.join('\n\n');
  }
}
