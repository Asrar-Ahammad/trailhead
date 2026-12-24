import 'package:shared_preferences/shared_preferences.dart';

class AiUsage {
  AiUsage(this.prefs);
  final SharedPreferences prefs;
  static const _local = 'ai_usage.local';
  static const _cloud = 'ai_usage.cloud';
  static const _last = 'ai_usage.lastCloud';
  int get local => prefs.getInt(_local) ?? 0;
  int get cloud => prefs.getInt(_cloud) ?? 0;
  DateTime? get last =>
      DateTime.tryParse(prefs.getString(_last) ?? '')?.toLocal();

  // Diagnostics must never interrupt a workout or a provider response.
  static Future<void> record({required bool remote}) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = remote ? _cloud : _local;
      await Future.wait([
        prefs.setInt(key, (prefs.getInt(key) ?? 0) + 1),
        if (remote)
          prefs.setString(_last, DateTime.now().toUtc().toIso8601String()),
      ]);
    } catch (_) {}
  }
}
