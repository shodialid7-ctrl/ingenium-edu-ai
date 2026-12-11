import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../lib/main.dart';

void main() {
  testWidgets('desktop dashboard, offline exam and appearance settings', (tester) async {
    SharedPreferences.setMockInitialValues({'language':'en'});
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const StudyHome());
    await tester.pumpAndSettle();
    expect(find.text('Learn without limits'), findsOneWidget);
    expect(find.byType(NavigationRail), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Review'));
    await tester.pumpAndSettle();
    expect(find.text('No cards due'), findsOneWidget);
    await tester.tap(find.byTooltip('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('glass'), isFalse);
    expect(prefs.getBool('dark'), isFalse);
    await tester.tap(find.byTooltip('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Low effects'));
    await tester.pumpAndSettle();
    expect(prefs.getBool('lowEffects'), isTrue);
    expect(tester.takeException(), isNull);
  });
}
