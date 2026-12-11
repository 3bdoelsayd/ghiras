import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/features/onboarding/views/onboarding_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('onb').path);
    await Hive.openBox('settings');
    final cairo = FontLoader('Cairo');
    cairo.addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
    await cairo.load();
  });

  testWidgets('pages', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: const OnboardingScreen(),
    ));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pumpAndSettle();
    await expectLater(find.byType(OnboardingScreen), matchesGoldenFile('goldens/onb_p1.png'));
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await tester.pumpAndSettle();
      await expectLater(
          find.byType(OnboardingScreen), matchesGoldenFile('goldens/onb_p${i + 2}.png'));
    }
  });
}
