typedef YouGpxImportSummary = ({
  int importedCount,
  List<String> failedFiles,
});

abstract class YouGpxImportRepository {
  Future<YouGpxImportSummary> importGpxFiles(List<String> filePaths);
}
