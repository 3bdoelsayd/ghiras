import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:get/get.dart';
import 'package:ghiras/features/tasbeeh/views/tasbeeh_screen.dart';
import 'package:ghiras/features/athkar/athkar_screen.dart';
import 'package:ghiras/features/quran/tasmee_screen.dart';
import 'package:ghiras/features/quran/logic/mushaf_controller.dart';
import 'package:ghiras/features/quran/data/quran_database_service.dart';

/// لقطات حقيقية من شاشات التطبيق، بتتاخد بالمحرك نفسه مش برسم.
/// بتتولّد بـ `flutter test --update-goldens test/onboarding_shots_test.dart`
/// وبتتحوّل لملفات في assets/onboarding/ لشاشات الترحيب.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('onb').path);
    await Hive.openBox('settings');
    final cairo = FontLoader('Cairo');
    cairo.addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
    await cairo.load();
  });

  Future<void> shot(WidgetTester tester, Widget screen, String name) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Cairo', useMaterial3: true),
      home: screen,
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('المسبحة', (tester) async {
    await shot(tester, const TasbeehScreen(), 'onb_tasbeeh');
  });

  testWidgets('التسميع', (tester) async {
    Get.put(MushafController());
    await shot(tester, const TasmeeScreen(pageNumber: 562), 'onb_tasmee');
  });

  testWidgets('الأذكار', (tester) async {
    await shot(tester, const AthkarScreen(), 'onb_athkar');
  });
}
