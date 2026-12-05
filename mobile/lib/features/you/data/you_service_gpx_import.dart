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
    final failedFiles = <String>[];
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

        await _historyRepository.saveRun(run, points);
        importedCount++;
      } catch (_) {
        failedFiles.add(fileName);
      }
    }

    return YouGpxImportResponseModel(
      importedCount: importedCount,
      failedFiles: failedFiles,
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
