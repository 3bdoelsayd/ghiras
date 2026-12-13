import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ghiras/features/statistics/statistics_screen.dart';

/// الترقية من حالة قديمة: الإحصائيات على بيانات كتبتها النسخة القديمة.
Widget wrap(Widget child) => ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(home: child),
    );

Map<String, dynamic> oldFormat({
  required int lastReadPage,
  required List<int> readPages,
  String id = 'old',
}) =>
    {
      // نفس مفاتيح النسخة القديمة بالحرف: مفيش lastPortionDate.
      'id': id,
      'title': 'ختمة قديمة',
      'startDate': DateTime(2026, 11, 20).toIso8601String(),
      'durationDays': 30,
      'initialPage': 1,
      'lastReadPage': lastReadPage,
      'readPages': readPages,
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    Hive.init(Directory.systemTemp.createTempSync('upgradestats').path);
    await Hive.openBox('settings');
    await Hive.openBox('khatmah_box');
  });

  Future<void> pumpStats(WidgetTester tester) async {
    await tester.pumpWidget(wrap(const StatisticsScreen()));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pumpAndSettle();
  }

  testWidgets('ترقية: ختمة قديمة مكتملة لسه في القائمة بتتحسب', (tester) async {
    await tester.runAsync(() async {
      await Hive.box('settings').clear();
      await Hive.box('khatmah_box').put('khatmat_list', [
        oldFormat(
            lastReadPage: 604, readPages: [for (var i = 1; i <= 604; i++) i]),
      ]);
    });
    await pumpStats(tester);
    expect(find.text('1'), findsOneWidget); // ختمة مكتملة
    expect(find.text('604'), findsOneWidget); // صفحة مقروءة
  });

  testWidgets('ترقية: ختمة قديمة اتشالت والعدّاد المحفوظ بتتحسب',
      (tester) async {
    await tester.runAsync(() async {
      await Hive.box('settings').clear();
      await Hive.box('settings').put('total_completed_khatmat', 1);
      await Hive.box('khatmah_box').put('khatmat_list', []);
    });
    await pumpStats(tester);
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('ترقية: مفيش سجل ومفيش عدّاد — الرقم صفر مش مخترع',
      (tester) async {
    await tester.runAsync(() async {
      await Hive.box('settings').clear();
      await Hive.box('khatmah_box').put('khatmat_list', []);
    });
    await pumpStats(tester);
    expect(find.text('0'), findsWidgets);
  });

  testWidgets('ترقية: وقوف على ٦٠٤ وبعض الصفحات ناقصة — بتتحسب ختمة',
      (tester) async {
    // الحالة اللي وقفت على ٦٠٥: آخر وقوف ٦٠٤، والصفحات المسجلة أقل من ٦٠٤.
    await tester.runAsync(() async {
      await Hive.box('settings').clear();
      await Hive.box('khatmah_box').put('khatmat_list', [
        oldFormat(
            lastReadPage: 604, readPages: [for (var i = 1; i <= 600; i++) i]),
      ]);
    });
    await pumpStats(tester);
    expect(find.text('1'), findsOneWidget); // ختمة مكتملة
    expect(find.text('600'), findsOneWidget); // الصفحات المسجلة
  });

  testWidgets('حالة قديمة فيها ٦٠٥: الصفحات بتعد ٦٠٤ بالكتير', (tester) async {
    await tester.runAsync(() async {
      await Hive.box('settings').clear();
      await Hive.box('khatmah_box').put('khatmat_list', [
        oldFormat(
            lastReadPage: 605,
            readPages: [for (var i = 1; i <= 605; i++) i]),
      ]);
    });
    await pumpStats(tester);
    expect(find.text('605'), findsNothing);
    expect(find.text('604'), findsOneWidget);
  });
}
