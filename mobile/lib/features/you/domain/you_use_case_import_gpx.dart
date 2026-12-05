import 'you_repository_gpx_import.dart';

class ImportGpxActivities {
  const ImportGpxActivities(this._repository);

  final YouGpxImportRepository _repository;

  Future<YouGpxImportSummary> call(List<String> filePaths) async {
    if (filePaths.isEmpty) {
      return (importedCount: 0, failedFiles: const <String>[]);
    }
    return _repository.importGpxFiles(filePaths);
  }
}
