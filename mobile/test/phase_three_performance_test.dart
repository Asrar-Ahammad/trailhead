import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:trailhead_mobile/features/history/application/flyover_video_exporter.dart';
import 'package:trailhead_mobile/features/history/domain/flyover_timeline_model.dart';
import 'package:trailhead_mobile/features/history/state_management/history_bloc_flyover_playback.dart';
import 'package:trailhead_mobile/features/navigation/presentation/navigation_widget_retained_tabs.dart';
import 'package:trailhead_mobile/features/run_tracking/application/workout_notification_updates.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/data/models/run_point_isar.dart';
import 'package:trailhead_mobile/features/run_tracking/domain/route_point_view.dart';

void main() {
  testWidgets(
    'tab mounts on first visit, mutes its tickers and retains state',
    (tester) async {
      Widget tabs(int index) => MaterialApp(
        home: Scaffold(
          body: RetainedTabs(
            index: index,
            children: const [Text('Home'), TextField(), Text('You')],
          ),
        ),
      );
      await tester.pumpWidget(tabs(0));
      expect(find.byType(TextField, skipOffstage: false), findsNothing);
      await tester.pumpWidget(tabs(1));
      await tester.enterText(find.byType(TextField), 'workout');
      final field = find.byType(TextField, skipOffstage: false);
      final original = tester.state(field);
      await tester.pumpWidget(tabs(2));
      expect(TickerMode.valuesOf(tester.element(field)).enabled, isFalse);
      await tester.pumpWidget(tabs(1));
      expect(TickerMode.valuesOf(tester.element(field)).enabled, isTrue);
      expect(tester.state(field), same(original));
      expect(find.text('workout'), findsOneWidget);
    },
  );

  test('route views retain each frame and every point across appends', () {
    final source = List.generate(4000, (index) => LatLng(1, index / 100000));
    final first = RoutePointView(source, after: const [LatLng(2, 3)]);
    source.add(const LatLng(4, 5));
    expect(first.length, 4001);
    expect(first.last, const LatLng(2, 3));
    expect(first.take(4000), source.take(4000));
    expect(() => first.clear(), throwsUnsupportedError);
    final timeline = FlyoverTimeline.fromRunPoints([
      for (var i = 0; i < 120; i++)
        RunPointIsar()
          ..lat = 1
          ..lng = 1 + i / 1000
          ..timestamp = DateTime.utc(2026, 1, 1, 0, i)
          ..sequence = i,
    ]);
    for (var i = 0; i <= 60; i++) {
      final t = i / 60;
      final sample = timeline.sampleAt(t);
      final route = timeline.routeAt(t, position: sample.point);
      if (i == 0) {
        expect(route.remaining, timeline.fullRoutePoints);
      } else if (i == 60) {
        expect(route.traveled, timeline.fullRoutePoints);
        expect(route.remaining, isEmpty);
      } else {
        expect(route.traveled.last, sample.point);
        expect(route.remaining.first, sample.point);
        expect([
          ...route.traveled.take(route.traveled.length - 1),
          ...route.remaining.skip(1),
        ], timeline.fullRoutePoints);
      }
    }
  });

  test(
    'notification queue deduplicates, retries failures and drops stale work',
    () async {
      final first = Completer<bool>();
      final sent = <String>[];
      final queue = WorkoutNotificationUpdates((message) async {
        sent.add(message.text);
        if (sent.length == 1) return first.future;
        return sent.length != 3;
      });
      void send(String text) => queue.update((title: 'Run', text: text));
      send('1');
      send('2');
      send('3');
      expect(sent, ['1']);
      first.complete(true);
      await Future<void>.delayed(Duration.zero);
      send('3');
      send('4');
      await Future<void>.delayed(Duration.zero);
      send('4');
      await Future<void>.delayed(Duration.zero);
      queue.close();
      send('5');
      expect(sent, ['1', '3', '4', '4']);
    },
  );

  test(
    'encoder crops odd pixel edges without shifting rows or copying even frames',
    () {
      final bytes = Uint8List.fromList(List.generate(120, (i) => i));
      final data = ByteData.sublistView(bytes, 4, 104);
      final expected = [
        for (var y = 0; y < 4; y++) ...bytes.sublist(4 + y * 20, 20 + y * 20),
      ];
      expect(FlyoverVideoExporter.evenFrameBytes(data, 5, 5), expected);
      final view = FlyoverVideoExporter.evenFrameBytes(data, 4, 4);
      bytes[4] = 100;
      expect(view.first, 100);
      expect(view.length, 64);
    },
  );

  testWidgets('cancelled flyover finishes once and removes partial video', (
    tester,
  ) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      Center(
        child: RepaintBoundary(
          key: key,
          child: const SizedBox(width: 100, height: 101),
        ),
      ),
    );
    final dir = Directory.systemTemp.createTempSync('trailhead_video');
    addTearDown(() => dir.deleteSync(recursive: true));
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    final exporter = FlyoverVideoExporter();
    final calls = <String>[];
    late File output;
    messenger.setMockMethodCallHandler(
      const MethodChannel('flutter_quick_video_encoder/methods'),
      (call) async {
        calls.add(call.method);
        if (call.method == 'setup') {
          output = File(call.arguments['filepath'] as String)
            ..writeAsStringSync('partial');
          exporter.cancel();
        }
        return null;
      },
    );
    await tester.runAsync(() async {
      final bloc = FlyoverPlaybackBloc(
        timeline: FlyoverTimeline.fromRunPoints([]),
      );
      try {
        final result = await exporter
            .recordAndExport(
              repaintKey: key,
              controller: bloc,
              run: RunIsar(),
              onProgress: (_, _) {},
            )
            .timeout(const Duration(seconds: 5));
        expect(result, isNull);
        expect(calls, ['setup', 'finish']);
        expect(output.existsSync(), isFalse);
      } finally {
        await bloc.close().timeout(const Duration(seconds: 5));
      }
    });
  });
}
