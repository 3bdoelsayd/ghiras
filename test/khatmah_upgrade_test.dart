import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ghiras/features/khatmah/data/khatmah_model.dart';
import 'package:ghiras/features/khatmah/logic/khatmah_controller.dart';
import 'package:ghiras/features/quran/data/page_surah_map.dart';

/// الترقية من حالة قديمة (النسخة اللي قبل الإصلاح) من غير أي لمس لبيانات
/// حد: الختمات القديمة مكتوبة بنفس شكل الصندوق القديم — من غير
/// `lastPortionDate`، وبأرقام صفحات زي ما سابها الكود القديم.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    Hive.init(Directory.systemTemp.createTempSync('upgrade').path);
    await Hive.openBox('settings');
    await Hive.openBox('khatmah_box');
  });

  Future<void> seedKhatmat(List<Map<String, dynamic>> list) async {
    await Hive.box('khatmah_box').put('khatmat_list', list);
  }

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

  test('حالة قديمة: صفحة ٥٠ متسجلة والوقوف واقف على ٤٥ — الضغط بيسجلها', () async {
    await seedKhatmat([
      oldFormat(
          lastReadPage: 45, readPages: [for (var i = 1; i <= 50; i++) i]),
    ]);
    final c = KhatmahController();
    c.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(c.khatmat.length, 1);
    expect(c.khatmat.first.lastPortionDate, isNull); // حالة قديمة فعلاً
    expect(c.khatmat.first.lastReadPage, 45);

    // ده اللي بيحصل لما يدوس «أتممت القراءة» وهو على صفحة ٥٠.
    expect(c.updateProgress('old', 50), isTrue);
    expect(c.khatmat.first.lastReadPage, 50);

    // و«أتممت الورد» بيشتغل على نفس الحالة القديمة.
    expect(c.finishTodayPortion('old')?.status, WardStatus.firstToday);
    expect(c.khatmat.first.lastPortionDate, KhatmahModel.todayKey());
  });

  test('حالة قديمة: آخر المصحف ٦٠٤ — مفيش ٦٠٥ في أي مكان', () async {
    await seedKhatmat([
      oldFormat(
          lastReadPage: 604, readPages: [for (var i = 1; i <= 604; i++) i]),
    ]);
    final c = KhatmahController();
    c.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    final k = c.khatmat.first;
    expect(k.isComplete, isTrue);
    // الرقم اللي بيتبني عليه كارت الختمة: آخر وقوف + ١، مقصوص على ٦٠٤.
    expect((k.lastReadPage + 1).clamp(1, 604), 604);
    expect(k.targetPageForToday, lessThanOrEqualTo(604));
    // ومكتبة الصفحات ما بترميش على ٦٠٥.
    expect(PageSurahMap.getPageInfo(605)['surah'],
        PageSurahMap.getPageInfo(604)['surah']);
  });
}
