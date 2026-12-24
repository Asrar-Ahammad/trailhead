import 'package:isar/isar.dart';
import '../../run_tracking/data/models/run_isar.dart';
import '../domain/dashboard_summary.dart';
import 'model_library.dart';

class DashboardReader {
  DashboardReader(this.db, this.models);
  final Isar db;
  final ModelLibrary models;
  Future<String> lastWeek() async {
    if (models.inWorkout) return 'Weekly totals available after tracking.';
    final now = DateTime.now();
    final rows = await db.runIsars
        .where()
        .startTimeBetween(
          now.subtract(const Duration(days: 7)),
          now.add(const Duration(minutes: 5)),
        )
        .filter()
        .statusEqualTo('completed')
        .or()
        .statusIsNull()
        .findAll();
    return recentWeekSummary(rows, now);
  }
}
