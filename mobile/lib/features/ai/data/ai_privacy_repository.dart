import 'package:permission_handler/permission_handler.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'training_journal.dart';
import 'plan_store.dart';
import 'dart:io';
import 'package:isar/isar.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../application/voice_coach.dart';
import '../domain/ai_privacy.dart';
import 'ai_usage.dart';
import 'coach_memory.dart';
import 'model_library.dart';

Future<int> directoryBytes(Directory dir) async {
  if (!await dir.exists()) return 0;
  var bytes = 0;
  await for (final entry in dir.list(recursive: true, followLinks: false)) {
    if (entry is File) bytes += await entry.length();
  }
  return bytes;
}

class DevicePrivacyRepository implements PrivacyRepository {
  DevicePrivacyRepository(
    this.library,
    this.voice,
    this.memory,
    this.db,
    this.usage,
  );
  final ModelLibrary library;
  final VoiceCoach voice;
  final CoachMemory memory;
  final Isar db;
  final AiUsage usage;

  Future<T?> _read<T>(Future<T> Function() query) async {
    try {
      return await query();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PrivacySnapshot> inspect() async {
    final models = await _read(() async {
      final names = <String>[];
      var bytes = 0, partial = 0;
      for (final item in library.models) {
        final file = await library.file(item);
        final part = File('${file.path}.part');
        if (await part.exists()) partial += await part.length();
        if (await file.exists()) {
          names.add(item.name);
          bytes += await file.length();
        }
      }
      return (names, bytes, partial);
    });
    final memories = await _read(() async {
      var total = 0;
      for (var i = 0; i < CoachMemory.categories.length; i++) {
        if (await memory.read(i) != null) total++;
      }
      return total;
    });
    final permissions = <String>[];
    if (Platform.isAndroid || Platform.isIOS) {
      for (final entry in {
        'Location': Permission.locationWhenInUse,
        'Background location': Permission.locationAlways,
        'Activity recognition': Platform.isAndroid
            ? Permission.activityRecognition
            : Permission.sensors,
        'Notifications': Permission.notification,
      }.entries) {
        final status = await _read(() => entry.value.status);
        permissions.add('${entry.key} · ${status?.name ?? "unavailable"}');
      }
    }
    return (
      permissions: permissions,
      models: models?.$1 ?? const <String>[],
      modelBytes: models?.$2,
      partialBytes: models?.$3,
      voiceBytes: await _read(() async => directoryBytes(await voice.folder())),
      cacheBytes: await _read(() async => directoryBytes(await voice.cache())),
      memories: memories,
      analyses: await _read(
        () => db.runIsars.filter().aiAnalysisIsNotNull().count(),
      ),
      local: usage.local,
      cloud: usage.cloud,
      lastCloud: usage.last,
    );
  }

  @override
  Future<bool> export() async {
    if (library.inWorkout) throw StateError('Workout active');
    final memories = <Map<String, dynamic>>[];
    for (var i = 0; i < CoachMemory.categories.length; i++) {
      final item = await memory.read(i);
      if (item != null) memories.add(item);
    }
    final journal = await const TrainingJournal().storage.readAll();
    final analyses = await db.runIsars
        .filter()
        .aiAnalysisIsNotNull()
        .aiAnalysisProperty()
        .findAll();
    final data = jsonEncode({
      'version': 1,
      'memories': memories,
      'journal': {
        for (final e in journal.entries)
          if (e.key.startsWith(TrainingJournal.prefix))
            e.key.substring(TrainingJournal.prefix.length): jsonDecode(e.value),
      },
      'plans': await const PlanStore().read(),
      'analyses': analyses,
      'usage': {
        'local': usage.local,
        'cloud': usage.cloud,
        'lastCloud': usage.last?.toUtc().toIso8601String(),
      },
    });
    return await FilePicker.saveFile(
          fileName: 'trailhead-ai.json',
          bytes: Uint8List.fromList(utf8.encode(data)),
        ) !=
        null;
  }
}
