import 'dart:async';
import '../domain/route_point_view.dart';
import 'package:latlong2/latlong.dart';
import 'run_tracking_state_live_session.dart';

typedef RouteSeed = ({List<LatLng> points, int sequence});
typedef RouteAppend = ({String runId, int sequence, LatLng point});

Stream<List<LatLng>> watchRunRouteSnapshots({
  required RunTrackerState initial,
  required Stream<RunTrackerState> changes,
  required Future<RouteSeed> Function(String id) read,
  required Stream<RouteAppend> committed,
}) {
  String? activeId;
  var sequence = 0;
  var points = <LatLng>[];
  // Subscribe to both sources before reading. asyncMap queues transitions
  // and commits while recovery is in flight, including a stop or discard.
  return Stream<({String? id, RouteAppend? append})>.multi((output) {
        void session(RunTrackerState state) => output.add((
          id: state.status == 'idle' ? null : state.clientRunId,
          append: null,
        ));
        session(initial);
        final writes = committed.listen(
          (event) => output.add((id: event.runId, append: event)),
          onError: output.addError,
        );
        final states = changes.listen(
          session,
          onError: output.addError,
          onDone: output.close,
        );
        output.onCancel = () async {
          await states.cancel();
          await writes.cancel();
        };
      })
      .asyncMap<List<LatLng>?>((event) async {
        final append = event.append;
        if (append != null) {
          if (activeId != append.runId || append.sequence <= sequence) {
            return null;
          }
          sequence = append.sequence;
          points.add(append.point);
        } else {
          final id = event.id;
          if (id == activeId) return null;
          if (id == null) {
            activeId = null;
            points = [];
            return const [];
          }
          final seed = await read(id);
          points = List.of(seed.points);
          sequence = seed.sequence;
          activeId = id;
        }
        return RoutePointView(points);
      })
      .where((value) => value != null)
      .cast<List<LatLng>>();
}
