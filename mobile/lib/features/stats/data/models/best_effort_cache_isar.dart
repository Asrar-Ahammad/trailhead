import 'package:isar/isar.dart';

part 'best_effort_cache_isar.g.dart';

/// Positive IDs mirror RunIsar IDs. Row zero tracks cache validity.
@collection
class BestEffortCacheIsar {
  late Id id;
  int revision = 0;
  int version = 0;
  String? runId;
  DateTime? achievedAt;
  List<String> categories = [];
  List<double> values = [];
}
