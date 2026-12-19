import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/navigation/presentation/navigation_widget_jelly_nav_action.dart';
import 'package:trailhead_mobile/shared/theme/app_colors.dart';

void main() {
  const pill = ValueKey('pill');
  var taps = 0;
  Widget dock({
    required bool visible,
    bool importAction = false,
    bool reduced = false,
    bool busy = false,
  }) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Center(
        child: SizedBox(
          height: 60,
          child: JellyNavAction(
            visible: visible,
            busy: busy,
            colors: AppColors.dark,
            icon: importAction ? Icons.download : Icons.auto_awesome,
            tooltip: importAction ? 'Import' : 'Coach',
            navBar: const SizedBox(key: pill, width: 240, height: 60),
            onTap: () => taps++,
          ),
        ),
      ),
    ),
  );

  testWidgets('pill absorbs the outgoing icon and releases the next action', (
    tester,
  ) async {
    await tester.pumpWidget(dock(visible: true, importAction: true));
    final original = tester.getRect(find.byKey(pill));
    final button = tester.getRect(find.byTooltip('Import'));
    expect(button.left - original.right, closeTo(12, 0.01));
    await tester.tap(find.byTooltip('Import'));
    await tester.pumpAndSettle();
    expect(taps, 1);
    await tester.pumpWidget(dock(visible: false));
    await tester.pump(const Duration(milliseconds: 48));
    expect(find.byIcon(Icons.download), findsOneWidget);
    expect(find.byIcon(Icons.auto_awesome), findsNothing);
    expect(tester.getRect(find.byKey(pill)).left, greaterThan(original.left));
    await tester.tapAt(button.center);
    expect(taps, 1);
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.download), findsNothing);
    expect(tester.getCenter(find.byKey(pill)).dx, closeTo(400, 0.01));
    await tester.pumpWidget(dock(visible: true));
    await tester.pump(const Duration(milliseconds: 265));
    expect(tester.getRect(find.byKey(pill)).left, lessThan(original.left));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(pill)), original);
    expect(tester.getRect(find.byTooltip('Coach')), button);
    await tester.tap(find.byTooltip('Coach'));
    expect(taps, 2);
    await tester.pumpAndSettle();
  });

  testWidgets('reverse mid-snap, respect reduced motion and block busy taps', (
    tester,
  ) async {
    final before = taps;
    await tester.pumpWidget(dock(visible: true));
    await tester.pumpWidget(dock(visible: false));
    await tester.pump(const Duration(milliseconds: 80));
    final position = tester.getCenter(find.byKey(pill));
    await tester.pumpWidget(dock(visible: true));
    expect(tester.getCenter(find.byKey(pill)), position);
    await tester.pumpAndSettle();
    await tester.pumpWidget(dock(visible: false, reduced: true));
    expect(find.byTooltip('Coach'), findsNothing);
    await tester.pumpWidget(
      dock(visible: true, reduced: true, busy: true, importAction: true),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byTooltip('Import'));
    expect(taps, before);
    await tester.pumpWidget(dock(visible: false, reduced: true));
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
