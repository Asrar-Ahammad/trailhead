import '../domain/you_repository_gpx_import.dart';
import 'you_request_model_gpx_import.dart';
import 'you_service_gpx_import.dart';

class YouGpxImportRepositoryImpl implements YouGpxImportRepository {
  const YouGpxImportRepositoryImpl(this._service);

  final YouGpxImportService _service;

  @override
  Future<YouGpxImportSummary> importGpxFiles(List<String> filePaths) async {
    final response = await _service.importFiles(
      YouGpxImportRequestModel(filePaths: filePaths),
    );
    return (
      importedCount: response.importedCount,
      failedFiles: response.failedFiles,
    );
  }
}
