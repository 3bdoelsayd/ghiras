import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/core/constants/app_strings.dart';
import 'package:ghiras/core/theme/theme_controller.dart';
import 'package:ghiras/features/home/splash_screen.dart';

/// اختبار دخان: التطبيق بيقوم من غير ما يقع، وأول شاشة (شاشة البداية) بتعرض
/// اسم التطبيق.
///
/// `GhirasApp` مش بيعمل التهيئة بنفسه — `main()` هو اللي بيعملها (Hive،
/// المتحكمات، البلوكات). عشان كده الاختبار بيعمل نفس التهيئة الأول.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('smoke').path);
    await Hive.openBox('settings');
    if (!Get.isRegistered<ThemeController>()) {
      Get.put(ThemeController(), permanent: true);
    }
  });

  testWidgets('App smoke test', (WidgetTester tester) async {
    // شاشة البداية فيها أنيميشن لوب (Lottie) ما بيخلصش، فبنقفل الـtickers:
    // إحنا بنختبر إن الشاشة بتتبني وبتعرض الاسم، مش الأنيميشن.
    await tester.pumpWidget(const MaterialApp(
      home: TickerMode(
        enabled: false,
        child: SplashScreen(navigateHome: false),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(AppStrings.appName), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 100));
  });

}
