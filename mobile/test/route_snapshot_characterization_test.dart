import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:trailhead_mobile/features/run_tracking/state_management/run_tracking_route_snapshots.dart';
import 'package:trailhead_mobile/shared/state_management/global/run_tracking_cubit_live_session.dart';

void main() {
  test(
    'a transition during the first route read still clears the map',
    () async {
      final states = StreamController<RunTrackerState>.broadcast(sync: true);
      final reading = Completer<void>();
      final firstSnapshot = Completer<List<LatLng>>();
      final routes = watchRunRouteSnapshots(
        initial: RunTrackerState(status: 'running', clientRunId: 'run-1'),
        changes: states.stream,
        committed: const Stream.empty(),
        read: (id) async {
          reading.complete();
          return (points: await firstSnapshot.future, sequence: 1);
        },
      ).toList();
      await reading.future;
      states.add(RunTrackerState(status: 'idle'));
      final closing = states.close();
      firstSnapshot.complete([const LatLng(1, 2)]);
      expect(await routes, [
        [const LatLng(1, 2)],
        <LatLng>[],
      ]);
      await closing;
    },
  );
  test(
    'ticks and pause do not reload, overlapping commits append exactly once',
    () async {
      final states = StreamController<RunTrackerState>.broadcast(sync: true);
      final writes = StreamController<RouteAppend>.broadcast(sync: true);
      final reading = Completer<void>();
      final seed = Completer<RouteSeed>();
      final running = RunTrackerState(status: 'running', clientRunId: 'a');
      var reads = 0;
      const a = LatLng(1, 2);
      const b = LatLng(2, 3);
      final result = watchRunRouteSnapshots(
        initial: running,
        changes: states.stream,
        committed: writes.stream,
        read: (id) {
          reads++;
          if (!reading.isCompleted) reading.complete();
          return seed.future;
        },
      ).toList();
      await reading.future;
      writes.add((runId: 'a', sequence: 1, point: a));
      states.add(running.copyWith(durationS: 1));
      states.add(running.copyWith(status: 'paused'));
      states.add(running);
      writes.add((runId: 'a', sequence: 2, point: b));
      states.add(RunTrackerState(status: 'idle'));
      writes.add((runId: 'a', sequence: 3, point: b));
      seed.complete((points: [a], sequence: 1));
      await states.close();
      final snapshots = await result;
      expect(snapshots, [
        [a],
        [a, b],
        <LatLng>[],
      ]);
      expect(reads, 1);
      expect(() => snapshots.first[0] = b, throwsUnsupportedError);
      await writes.close();
    },
  );

  test('one initial read for 3600 timer ticks and 3600 saved points', () async {
    final states = StreamController<RunTrackerState>.broadcast(sync: true);
    final writes = StreamController<RouteAppend>.broadcast(sync: true);
    final running = RunTrackerState(status: 'running', clientRunId: 'long');
    var reads = 0;
    final routes = watchRunRouteSnapshots(
      initial: running,
      changes: states.stream,
      committed: writes.stream,
      read: (id) async {
        reads++;
        return (points: <LatLng>[], sequence: 0);
      },
    ).toList();
    for (var second = 1; second <= 3600; second++) {
      states.add(running.copyWith(durationS: second));
      writes.add((
        runId: 'long',
        sequence: second,
        point: LatLng(10, second / 100000),
      ));
    }
    await states.close();
    final snapshots = await routes;
    expect(reads, 1);
    expect(snapshots, hasLength(3601));
    expect(snapshots[1], hasLength(1));
    expect(snapshots.last, hasLength(3600));
    expect(snapshots.last.last, const LatLng(10, 0.036));
    await writes.close();
  });
}
