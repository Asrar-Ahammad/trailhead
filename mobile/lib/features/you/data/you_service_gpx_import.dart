import 'dart:io';
import 'package:flutter/foundation.dart';
import '../../history/data/run_history_repository.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../../run_tracking/data/models/run_point_isar.dart';
import '../domain/you_use_case_parse_gpx.dart';
import 'you_request_model_gpx_import.dart';
import 'you_response_model_gpx_import.dart';

ParsedGpxActivity _parseGpxInIsolate(
  ({String xmlContent, String? fallbackTitle}) input,
) => parseGpxActivity(input.xmlContent, fallbackTitle: input.fallbackTitle);

class YouGpxImportService {
  const YouGpxImportService(this._historyRepository);

  final RunHistoryRepository _historyRepository;

  Future<YouGpxImportResponseModel> importFiles(
    YouGpxImportRequestModel request,
  ) async {
    var importedCount = 0;
    final failed = <int>{};
    final pending = <({int index, ImportedRun item})>[];
    var pointCount = 0;

    Future<void> flush() async {
      if (pending.isEmpty) return;
      try {
        await _historyRepository.insertImportedRuns([
          for (final entry in pending) entry.item,
        ]);
        importedCount += pending.length;
      } catch (_) {
        // A bad file must not roll back other files in the same batch.
        for (final entry in pending) {
          try {
            await _historyRepository.insertImportedRuns([entry.item]);
            importedCount++;
          } catch (_) {
            failed.add(entry.index);
          }
        }
      }
      pending.clear();
      pointCount = 0;
    }

    final batchTimestamp = DateTime.now().microsecondsSinceEpoch;

    for (var i = 0; i < request.filePaths.length; i++) {
      final path = request.filePaths[i];
      final fileName = _fileNameFromPath(path);
      try {
        final content = await File(path).readAsString();
        final fallbackTitle = _titleFromFileName(fileName);
        final parsed = await compute(_parseGpxInIsolate, (
          xmlContent: content,
          fallbackTitle: fallbackTitle,
        ));

        final clientRunId = 'gpx_${batchTimestamp}_$i';
        final now = DateTime.now();
        final run = RunIsar()
          ..clientRunId = clientRunId
          ..title = parsed.title
          ..activityType = parsed.activityType
          ..startTime = parsed.startTime
          ..endTime = parsed.endTime
          ..distanceM = parsed.distanceM
          ..durationS = parsed.durationS
          ..avgPaceSPerKm = parsed.avgPaceSPerKm
          ..elevationGainM = parsed.elevationGainM
          ..avgCadenceSpm = parsed.avgCadenceSpm
          ..status = 'completed'
          ..synced = false
          ..lastModifiedAt = now;

        final points = parsed.points
            .map(
              (pt) => RunPointIsar()
                ..clientRunId = clientRunId
                ..lat = pt.lat
                ..lng = pt.lng
                ..elevation = pt.elevation
                ..timestamp = pt.timestamp
                ..speed = pt.speed
                ..cadence = pt.cadence
                ..isPaused = false
                ..sequence = pt.sequence,
            )
            .toList(growable: false);

        if (pointCount + points.length > 8192) await flush();
        pending.add((index: i, item: (run: run, points: points)));
        pointCount += points.length;
        if (pending.length >= 12 || pointCount >= 8192) await flush();
      } catch (_) {
        failed.add(i);
      }
    }

    await flush();
    if (importedCount > 0) await _historyRepository.finishImport();
    return YouGpxImportResponseModel(
      importedCount: importedCount,
      failedFiles: [
        for (final index in failed.toList()..sort())
          _fileNameFromPath(request.filePaths[index]),
      ],
    );
  }

  String _fileNameFromPath(String path) {
    final normalized = path.replaceAll('\\', '/');
    final slashIndex = normalized.lastIndexOf('/');
    return slashIndex >= 0 ? normalized.substring(slashIndex + 1) : normalized;
  }

  String _titleFromFileName(String fileName) {
    final dotIndex = fileName.lastIndexOf('.');
    final baseName = dotIndex > 0 ? fileName.substring(0, dotIndex) : fileName;
    return baseName.replaceAll(RegExp(r'[_-]+'), ' ').trim();
  }
}
