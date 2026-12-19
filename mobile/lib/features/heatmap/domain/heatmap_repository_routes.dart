import '../../run_tracking/data/models/run_isar.dart';
import 'heatmap_entity_route.dart';

abstract interface class HeatmapRepository {
  /// Loads all GPS-bearing activities as simplified route polylines.
  Future<List<HeatmapRoute>> loadRoutes();

  /// Loads full [RunIsar] records for the given [clientRunIds], newest first.
  Future<List<RunIsar>> loadRunsByIds(List<String> clientRunIds);
}
