import 'package:isar/isar.dart';

import 'models/run_point_isar.dart';

Future<List<RunPointIsar>> readRecordedRoute(Isar isar, String runId) async =>
    orderRecordedRoute(
      await isar.runPointIsars.filter().clientRunIdEqualTo(runId).findAll(),
    );

List<RunPointIsar> orderRecordedRoute(Iterable<RunPointIsar> points) =>
    points.where((point) {
    final lat = point.lat;
    final lng = point.lng;
    return lat != null && lng != null &&
        lat.isFinite && lng.isFinite && lat.abs() <= 90 && lng.abs() <= 180;
    }).toList(growable: false)..sort((a, b) {
      final aTime = a.timestamp;
      final bTime = b.timestamp;
      if (aTime != null && bTime != null) {
        final byTime = aTime.compareTo(bTime);
        if (byTime != 0) return byTime;
      } else if (aTime != bTime) {
        return aTime == null ? -1 : 1;
      }
      final bySequence = a.sequence.compareTo(b.sequence);
      return bySequence == 0 ? a.id.compareTo(b.id) : bySequence;
    });
