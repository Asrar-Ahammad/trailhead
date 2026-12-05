class YouGpxImportResponseModel {
  const YouGpxImportResponseModel({
    required this.importedCount,
    required this.failedFiles,
  });

  final int importedCount;
  final List<String> failedFiles;
}
