import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TrainingJournal {
  const TrainingJournal({this.storage = const FlutterSecureStorage()});
  final FlutterSecureStorage storage;
  static const prefix = 'trailhead.journal.v1.';
  static const scales = [
    'Effort',
    'Energy',
    'Mood',
    'Sleep quality',
    'Satisfaction',
  ];
  String key(String id) => '$prefix${sha256.convert(utf8.encode(id))}';
  Future<Map<String, dynamic>> read(String id) async {
    final raw = await storage.read(key: key(id));
    return raw == null ? {} : jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> save(String id, Map<String, dynamic> record) async {
    if (id.isEmpty) throw ArgumentError('Activity ID required');
    final data = <String, dynamic>{
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    for (final k in scales) {
      final rating = record[k];
      if (rating == null) continue;
      if (rating is! int || rating < 1 || rating > 5) {
        throw ArgumentError('Choose 1–5');
      }
      data[k] = rating;
    }
    for (final k in ['notes', 'tags']) {
      final text = (record[k] as String? ?? '').trim();
      if (text.length > (k == 'tags' ? 100 : 1000)) {
        throw ArgumentError('Note too long');
      }
      if (text.isNotEmpty) data[k] = text;
    }
    if (record['discomfort'] is bool) data['discomfort'] = record['discomfort'];
    await storage.write(key: key(id), value: jsonEncode(data));
  }

  Future<void> delete(String id) => storage.delete(key: key(id));
  Future<void> clear() async {
    for (final key in (await storage.readAll()).keys.toList().where(
      (k) => k.startsWith(prefix),
    )) {
      await storage.delete(key: key);
    }
  }
}
