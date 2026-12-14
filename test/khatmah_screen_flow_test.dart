import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ghiras/features/khatmah/logic/khatmah_controller.dart';
import 'package:ghiras/features/khatmah/views/khatmah_screen.dart';

/// شاشة الختمة الحقيقية: الضغط على «أتممت الورد» لازم يغيّر أرقام الكارت
/// (من/إلى) في نفس اللحظة — مش بس يعرض رسالة نجاح.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    Hive.init(Directory.systemTemp.createTempSync('khatmaui').path);
    await Hive.openBox('settings');
    final box = await Hive.openBox('khatmah_box');
    await box.put('khatmat_list', [
      {
        'id': 'k1',
        'title': 'ختمة جديدة',
        'startDate': DateTime(2026, 12, 1).toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': 21,
        'lastPortionDate': null,
        'readPages': [for (var i = 1; i <= 21; i++) i],
      }
    ]);
    // الكنترولر بيتعمل بره الـfake async عشان onInit يفتح الصندوق فعلاً.
    Get.put<KhatmahController>(KhatmahController(), permanent: true);
    await Future<void>.delayed(const Duration(milliseconds: 250));

    final icons = FontLoader('MaterialIcons')
      ..addFont(File(
              '/downloads/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
          .readAsBytes()
          .then((List<int> b) => ByteData.view(Uint8List.fromList(b).buffer)));
    await icons.load();
    final cairo = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
    await cairo.load();
  });

  testWidgets('«أتممت الورد» بيحدّث أرقام الكارت', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    final controller = Get.find<KhatmahController>();
    expect(controller.khatmat.length, 1);
    expect(controller.khatmat.first.lastReadPage, 21);

    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Cairo', useMaterial3: true),
      home: const KhatmahScreen(),
    ));
    await tester.pump(const Duration(milliseconds: 300));

    // قبل الضغط: وردك القادم من صفحة ٢٢ إلى صفحة ٤١، ومعروض بالقرآن كمان.
    expect(find.textContaining('صفحة 22'), findsOneWidget);
    expect(find.textContaining('صفحة 41'), findsOneWidget);
    expect(find.textContaining('سورة'), findsWidgets);
    expect(find.text('وردك القادم بإذن الله'), findsOneWidget);

    await tester.tap(find.text('أتممت الورد'));
    await tester.pump(const Duration(milliseconds: 300));

    // بعد الضغط: الورد اللي فات اتسجل، واللي بعده اتفتح على طول.
    final int perDay = controller.khatmat.first.pagesPerDay;
    expect(controller.khatmat.first.lastReadPage, 41);
    expect(controller.khatmat.first.todayWardEnd, 41 + perDay);
    expect(find.textContaining('صفحة 42'), findsOneWidget);
    expect(find.textContaining('صفحة ${41 + perDay}'), findsOneWidget);
    expect(find.textContaining('تم تسجيل'), findsWidgets);

    // القراءة جوه الورد الجديد مسموحة وبتتسجل.
    for (var p = 42; p <= 50; p++) {
      expect(controller.updateProgress('k1', p), isTrue);
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(controller.khatmat.first.lastReadPage, 50);
    // وبعد نهاية الورد الجديد ممنوعة.
    expect(controller.updateProgress('k1', 41 + perDay + 1), isFalse);

    // وضغطة تانية في نفس اليوم: تسجل الورد الجديد وتفتح اللي بعده.
    ScaffoldMessenger.of(tester.element(find.byType(KhatmahScreen)))
        .clearSnackBars();
    await tester.pumpAndSettle();
    await tester.tap(find.text('أتممت الورد'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.khatmat.first.lastReadPage, 41 + perDay);
    expect(controller.khatmat.first.todayWardEnd, 41 + perDay * 2);
    expect(find.textContaining('اتسجل ورد كمان'), findsWidgets);
  });
}
