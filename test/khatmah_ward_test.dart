import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ghiras/features/khatmah/data/khatmah_model.dart';
import 'package:ghiras/features/khatmah/logic/khatmah_controller.dart';
import 'package:ghiras/features/quran/data/page_surah_map.dart';

/// «أتممت الورد» وعدّاد الختمة: ورد واحد في اليوم، والعدّاد بيقف عند ٦٠٤.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    Hive.init(Directory.systemTemp.createTempSync('ward').path);
    await Hive.openBox('settings');
  });

  Future<Box> seed(List<Map<String, dynamic>> khatmat) async {
    final box = await Hive.openBox('khatmah_box');
    await box.clear();
    await box.put('khatmat_list', khatmat);
    return box;
  }

  Map<String, dynamic> khatmahMap({
    int lastReadPage = 0,
    List<int>? readPages,
    String? lastPortionDate,
    int? todayWardStart,
    int? todayWardEnd,
  }) =>
      {
        'id': 'k1',
        'title': 'ختمة جديدة',
        'startDate': DateTime(2026, 12, 1).toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': lastReadPage,
        'lastPortionDate': lastPortionDate,
        'todayWardStart': todayWardStart,
        'todayWardEnd': todayWardEnd,
        'readPages': readPages ?? <int>[],
      };

  test('«أتممت الورد» بيسجّل الورد ويفتح اللي بعده في نفس اليوم', () async {
    await seed([khatmahMap()]);
    final c = KhatmahController();
    c.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final perDay = c.khatmat.first.pagesPerDay;

    final first = c.finishTodayPortion('k1')!;
    expect(first.status, WardStatus.firstToday);
    expect(first.start, 1);
    expect(first.end, perDay);
    expect(first.nextStart, perDay + 1);
    expect(first.nextEnd, perDay * 2);
    expect(c.khatmat.first.lastReadPage, perDay);
    expect(c.khatmat.first.lastPortionDate, KhatmahModel.todayKey());
    expect(c.khatmat.first.todayWardEnd, perDay * 2);

    final second = c.finishTodayPortion('k1')!;
    expect(second.status, WardStatus.extraPages);
    expect(second.start, perDay + 1);
    expect(second.end, perDay * 2);
    expect(second.nextEnd, perDay * 3);
    expect(c.khatmat.first.lastReadPage, perDay * 2);
    expect(c.khatmat.first.todayWardEnd, perDay * 3);

    final third = c.finishTodayPortion('k1')!;
    expect(third.start, perDay * 2 + 1);
    expect(third.end, perDay * 3);
    expect(c.khatmat.first.lastReadPage, perDay * 3);
    expect(c.khatmat.first.readPages.contains(perDay * 3), isTrue);
  });

  test('بعد «أتممت الورد»: القراءة مسموحة لحد نهاية الورد الجديد وبس',
      () async {
    await seed([khatmahMap()]);
    final c = KhatmahController();
    c.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    final ward = c.finishTodayPortion('k1')!;
    final int newCap = c.khatmat.first.todayWardEnd!;
    expect(newCap, ward.nextEnd);

    // جوه الورد الجديد: بتتسجل.
    expect(c.updateProgress('k1', ward.end + 1), isTrue);
    expect(c.updateProgress('k1', newCap), isTrue);
    // وبعد نهايته: مرفوضة، والوقف ما بيتحركش.
    expect(c.updateProgress('k1', newCap + 1), isFalse);
    expect(c.khatmat.first.lastReadPage, newCap);
    expect(c.khatmat.first.readPages.contains(newCap + 1), isFalse);
  });

  test('بكرة: ورد جديد بيفتح لوحده بعد ما اليوم يتغيّر', () async {
    await seed([
      khatmahMap(
        lastReadPage: 41,
        readPages: [for (var i = 1; i <= 41; i++) i],
        lastPortionDate: '2026-12-13', // امبارح
        todayWardStart: 22,
        todayWardEnd: 41,
      ),
    ]);
    final c = KhatmahController();
    c.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    final k = c.khatmat.first;
    // ورد امبارح ما بيقفلش النهاردة.
    expect(k.wardRecordedToday, isFalse);
    final outcome = c.finishTodayPortion('k1')!;
    expect(outcome.status, WardStatus.firstToday);
    expect(outcome.start, 42);
    expect(outcome.end, 61);
  });

  test('تسجيل صفحة متسجلة قبل كده بيقدّم آخر صفحة وقف عندها', () async {
    // الصفحة ٥٠ متسجلة، لكن الوقوف لسه على ٤٥: الضغط على «أتممت القراءة»
    // لازم يقدّم الوقوف لـ ٥٠ بدل ما يعدّي من غير أي حاجة.
    await seed([
      khatmahMap(
          lastReadPage: 45, readPages: [for (var i = 1; i <= 50; i++) i]),
    ]);
    final c = KhatmahController();
    c.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(c.updateProgress('k1', 50), isTrue);
    expect(c.khatmat.first.lastReadPage, 50);
    // نفس الصفحة تاني: مفيش تغيير.
    expect(c.updateProgress('k1', 50), isFalse);
  });

  test('مفيش صفحة ٦٠٥ في خريطة الصفحات', () {
    final a = PageSurahMap.getPageInfo(605);
    final b = PageSurahMap.getPageInfo(604);
    expect(a['surah'], b['surah']);
    expect(a['juz'], b['juz']);
    // وأقل من ١ كمان.
    expect(PageSurahMap.getPageInfo(0)['surah'],
        PageSurahMap.getPageInfo(1)['surah']);
  });

  test('الختمة بتتحسب مكتملة عند ٦٠٤ وبس', () {
    final done = KhatmahModel(
      id: 'x',
      title: 't',
      startDate: DateTime(2026, 12, 1),
      lastReadPage: 604,
      readPages: [for (var i = 1; i <= 604; i++) i],
    );
    expect(done.isComplete, isTrue);
    expect(done.progress, 1.0);

    final almost = KhatmahModel(
      id: 'y',
      title: 't',
      startDate: DateTime(2026, 12, 1),
      lastReadPage: 603,
      readPages: [for (var i = 1; i <= 603; i++) i],
    );
    expect(almost.isComplete, isFalse);
  });
}
