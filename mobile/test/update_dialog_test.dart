import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ota_update/ota_update.dart';
import 'package:trailhead_mobile/features/haptics/domain/haptics_use_case_play_feedback.dart';
import 'package:trailhead_mobile/services/update_service.dart';
import 'package:trailhead_mobile/shared/state_management/global/haptics_cubit_feedback.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';
import 'package:trailhead_mobile/widgets/update_dialog.dart';

import 'support/home_fixtures.dart';

class _Updates extends UpdateService {
  late StreamController<OtaEvent> events;
  bool cancelled = false;

  @override
  Stream<OtaEvent> startDownload(String apkUrl) {
    events = StreamController<OtaEvent>(sync: true, onCancel: () async {});
    addTearDown(events.close);
    return events.stream;
  }

  @override
  Future<void> cancelDownload() async {
    cancelled = true;
  }
}

void main() {
  late _Updates service;
  setUp(() => service = _Updates());

  Future<void> download(WidgetTester tester) async {
    final repo = LayoutHapticsRepository();
    await tester.pumpWidget(
      BlocProvider(
        create: (_) => HapticsCubit(repo, PlayHapticFeedback(repo)),
        child: MaterialApp(
          theme: ThemeData.light().copyWith(
            extensions: const [AppColors.light],
          ),
          home: Scaffold(
            body: UpdateDialog(
              updateService: service,
              info: const UpdateInfo(
                version: '2.0.0',
                notes: 'New release',
                apkUrl: 'https://example.com/app.apk',
                htmlUrl: 'https://example.com',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Download update'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
  }

  testWidgets(
    'Download animates immediately then shows actual progress and installation',
    (tester) async {
      await download(tester);
      double? value() => tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value;
      expect(value(), isNull);
      for (final event in ['0', '', 'unknown']) {
        service.events.add(OtaEvent(OtaStatus.DOWNLOADING, event));
        await tester.pump();
        expect(value(), isNull);
      }
      for (final percent in [1, 42, 100]) {
        service.events.add(OtaEvent(OtaStatus.DOWNLOADING, '$percent'));
        await tester.pump();
        expect(find.text('Downloading… $percent%'), findsOneWidget);
        expect(value(), percent / 100);
      }
      service.events.add(OtaEvent(OtaStatus.INSTALLING, null));
      await tester.pump();
      expect(find.text('Opening installer…'), findsOneWidget);
    },
  );

  testWidgets('Retry clears stale progress and Cancel returns to the release', (
    tester,
  ) async {
    await download(tester);
    service.events.add(OtaEvent(OtaStatus.DOWNLOADING, '45'));
    await tester.pump();
    service.events.add(OtaEvent(OtaStatus.DOWNLOAD_ERROR, null));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Downloading…'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(service.cancelled, isTrue);
    expect(find.text('Download update'), findsOneWidget);
  });
}
