import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:trailhead_mobile/features/run_tracking/data/run_tracking_map_tile_client.dart';
import 'package:trailhead_mobile/features/run_tracking/presentation/widgets/run_tracking_widget_live_tiles.dart';

void main() {
  for (final stallHeaders in [true, false]) {
    test(
      'A stalled tile times out while waiting for ${stallHeaders ? 'headers' : 'body'}',
      () async {
        final body = StreamController<List<int>>(onCancel: () async {});
        final headers = Completer<http.StreamedResponse>();
        final aborted = Completer<void>();
        final client = MapTileClient(
          MockClient.streaming((request, stream) async {
            (request as http.Abortable).abortTrigger!.then((_) {
              aborted.complete();
              if (!stallHeaders) body.close();
            });
            if (stallHeaders) return headers.future;
            return http.StreamedResponse(body.stream, 200);
          }),
          timeoutDuration: const Duration(milliseconds: 50),
        );
        addTearDown(client.close);
        final result = client.get(Uri.parse('https://example.com/tile'));
        await expectLater(
          result.timeout(
            const Duration(seconds: 2),
            onTimeout: () => throw StateError('Request did not terminate'),
          ),
          throwsA(isA<TimeoutException>()),
        );
        await aborted.future.timeout(const Duration(seconds: 1));
      },
    );
  }

  testWidgets(
    'Record retries failed tiles without a camera move, and pauses offscreen',
    (tester) async {
      var online = false;
      Uri? firstRecovered;
      final counts = <Uri, int>{};
      final client = MapTileClient(
        MockClient((request) async {
          counts.update(request.url, (value) => value + 1, ifAbsent: () => 1);
          if (counts[request.url] == 2) firstRecovered ??= request.url;
          if (!online && request.url != firstRecovered) {
            throw http.ClientException('Connection closed', request.url);
          }
          return MockClient.pngResponse();
        }),
      );
      addTearDown(client.close);
      final provider = NetworkTileProvider(
        httpClient: client,
        cachingProvider: const DisabledMapCachingProvider(),
      );
      final controller = MapController();
      addTearDown(controller.dispose);
      Widget map(bool visible) => MaterialApp(
        home: TickerMode(
          enabled: visible,
          child: Center(
            child: SizedBox.square(
              dimension: 120,
              child: FlutterMap(
                mapController: controller,
                options: const MapOptions(initialZoom: 12),
                children: [LiveMapTiles(tileProvider: provider)],
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(map(true));
      await tester.pump();
      final center = controller.camera.center;
      expect(counts, isNotEmpty);
      expect(counts.values, everyElement(1));
      await tester.pump(const Duration(seconds: 2));
      expect(counts.values, everyElement(2));
      await tester.pumpWidget(map(false));
      await tester.pump(const Duration(seconds: 40));
      expect(counts.values, everyElement(2));
      online = true;
      await tester.pumpWidget(map(true));
      await tester.pump(const Duration(milliseconds: 1));
      expect(counts[firstRecovered], 2);
      expect(
        counts.entries
            .where((e) => e.key != firstRecovered)
            .map((e) => e.value),
        everyElement(3),
      );
      await tester.pump(const Duration(seconds: 40));
      expect(counts[firstRecovered], 2);
      expect(
        counts.entries
            .where((e) => e.key != firstRecovered)
            .map((e) => e.value),
        everyElement(3),
      );
      // Image decoding uses the engine clock. Drain its callbacks between frames.
      bool hasImage() => tester
          .widgetList<RawImage>(find.byType(RawImage))
          .any((image) => image.image != null);
      for (var i = 0; i < 30 && !hasImage(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(hasImage(), isTrue);
      expect(controller.camera.center, center);
      expect(controller.camera.zoom, 12);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
