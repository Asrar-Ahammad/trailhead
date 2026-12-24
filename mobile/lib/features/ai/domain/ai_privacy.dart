typedef PrivacySnapshot = ({
  List<String> models,
  List<String> permissions,
  int? modelBytes,
  int? partialBytes,
  int? voiceBytes,
  int? cacheBytes,
  int? memories,
  int? analyses,
  int local,
  int cloud,
  DateTime? lastCloud,
});

abstract interface class PrivacyRepository {
  Future<bool> export();
  Future<PrivacySnapshot> inspect();
}
