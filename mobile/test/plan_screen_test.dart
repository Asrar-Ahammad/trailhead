import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:trailhead_mobile/features/ai/data/plan_store.dart';
import 'package:trailhead_mobile/features/ai/domain/training_plan.dart';
import 'package:trailhead_mobile/features/ai/presentation/plan_screen.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';

void main() {
  testWidgets('narrow calendar supports pause and undo with enlarged text', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final now = DateTime.now();
    await const PlanStore().write([
      TrainingPlan.create(
        goal: 'Half marathon',
        activity: 'Run',
        experience: 'Regular',
        minutes: 30,
        start: now,
        target: day(now, 7),
        weekdays: {now.weekday},
      ),
    ]);
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark().copyWith(extensions: const [AppColors.dark]),
        home: MediaQuery(
          data: const MediaQueryData(
            disableAnimations: true,
            textScaler: TextScaler.linear(1.8),
          ),
          child: PlanScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Resume'), findsOneWidget);
    await tester.ensureVisible(find.text('Undo (1)'));
    await tester.tap(find.text('Undo (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Pause'), findsOneWidget);
    expect((await const PlanStore().read()).single.paused, false);
  });
}
