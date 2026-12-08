import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:just_audio/just_audio.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:ghiras/features/quran/data/quran_database_service.dart';
import 'package:ghiras/features/quran/logic/mushaf_controller.dart';
import 'package:ghiras/features/quran/tasmee_screen.dart';

/// القلب بالسحب جوه التسميع، من الطريقين: صفحة من المصحف، وسورة من تاب تسميع.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // مجلد قاعدة البيانات في الاختبار (التطبيق بيستخدم مجلد التطبيق على الجهاز).
    final dbDir = Directory.systemTemp.createTempSync('ghiras_db');
    await databaseFactory.setDatabasesPath(dbDir.path);
    Hive.init(Directory.systemTemp.createTempSync('ghiras_hive').path);
    await Hive.openBox('settings');
    // في التطبيق main() بيجهّز قاعدة البيانات قبل الواجهة، فبنعمل زيها هنا.
    await QuranDatabaseService.init();
  });

  Future<void> openScreen(WidgetTester tester, TasmeeScreen screen) async {
    tester.view.physicalSize = const Size(1600, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    Get.reset();
    Get.put(MushafController(), permanent: true);
    Get.put(AudioPlayer(), permanent: true);

    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(400, 800),
      builder: (_, __) => GetMaterialApp(home: screen),
    ));
    // تحميل الصفحة من قاعدة البيانات وملفات الوحدات حقيقي، فبنسيبه يخلص.
    // مفيش pumpAndSettle هنا: فيه مؤشر تحميل بيلف طول ما البيانات بتوصل.
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 250)));
      await tester.pump(const Duration(milliseconds: 50));
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
  }

  Future<void> swipe(WidgetTester tester, double dx) async {
    await tester.fling(find.byType(PageView), Offset(dx, 0), 1200);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 200)));
    await tester.pump(const Duration(milliseconds: 60));
  }

  testWidgets('وضع الصفحة: السحب بيقلب لصفحة 3', (tester) async {
    await openScreen(tester, const TasmeeScreen(pageNumber: 2));
    expect(find.text('تسميع - صفحة 2'), findsOneWidget);
    // الصفحة بقت مرسومة فعلاً (مش لسه بتتحمّل)، عشان السحب يعدّي على المحتوى.
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await swipe(tester, -600);

    expect(find.text('تسميع - صفحة 3'), findsOneWidget,
        reason: 'الصفحة ما اتقلبتش بالسحب');
  });

  testWidgets('وضع السورة: السحب بيقلب لصفحة 3 من البقرة', (tester) async {
    await openScreen(tester, const TasmeeScreen(pageNumber: 2, surah: 2));
    expect(find.textContaining('صفحة 2'), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);

    await swipe(tester, -600);

    expect(find.textContaining('صفحة 3'), findsWidgets,
        reason: 'الصفحة ما اتقلبتش بالسحب في وضع السورة');
  });

  testWidgets('السحب لليمين بيرجع لصفحة 1', (tester) async {
    await openScreen(tester, const TasmeeScreen(pageNumber: 2));
    expect(find.text('تسميع - صفحة 2'), findsOneWidget);

    await swipe(tester, 600);

    expect(find.text('تسميع - صفحة 1'), findsOneWidget,
        reason: 'الرجوع بالسحب لليمين ما اشتغلش');
  });
}
