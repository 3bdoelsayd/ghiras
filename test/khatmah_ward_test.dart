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
  }) =>
      {
        'id': 'k1',
        'title': 'ختمة جديدة',
        'startDate': DateTime(2026, 12, 1).toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': lastReadPage,
        'lastPortionDate': lastPortionDate,
        'readPages': readPages ?? <int>[],
      };

  test('«أتممت الورد» بيسجّل ورد واحد في اليوم', () async {
    await seed([khatmahMap()]);
    final c = KhatmahController();
    c.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    final target = c.khatmat.first.targetPageForToday;

    final first = c.finishTodayPortion('k1');
    expect(first?.status, WardStatus.firstToday);
    expect(c.khatmat.first.lastReadPage, target);
    expect(c.khatmat.first.lastPortionDate, KhatmahModel.todayKey());
    // حدود النهاردة اتجمّدت.
    expect(c.khatmat.first.todayWardStart, 1);
    expect(c.khatmat.first.todayWardEnd, target);

    // نفس اليوم تاني: مفيش رفض، بس مفيش حاجة جديدة (وما يعدّيش لورد بكرة).
    final again = c.finishTodayPortion('k1');
    expect(again?.status, WardStatus.nothingNew);
    expect(c.khatmat.first.lastReadPage, target);

    // بعد التراجع، يقدر يسجّل تاني.
    c.undoLastPortion('k1');
    expect(c.khatmat.first.lastPortionDate, isNull);
    expect(c.khatmat.first.todayWardEnd, isNull);
    expect(c.finishTodayPortion('k1')?.status, WardStatus.firstToday);
  });

  test('بعد الورد: القراءة الزيادة بتتسجل من غير ما تزحزح ورد النهاردة',
      () async {
    await seed([khatmahMap()]);
    final c = KhatmahController();
    c.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 150));

    final ward = c.finishTodayPortion('k1')!;
    final wardEnd = ward.end;
    expect(ward.status, WardStatus.firstToday);

    // قرا ٥ صفحات زيادة بعد الورد.
    for (var p = wardEnd + 1; p <= wardEnd + 5; p++) {
      expect(c.updateProgress('k1', p), isTrue);
    }
    expect(c.khatmat.first.lastReadPage, wardEnd + 5);
    // ورد النهاردة ثابت زي ما هو.
    expect(c.khatmat.first.todayWardStart, ward.start);
    expect(c.khatmat.first.todayWardEnd, wardEnd);
    expect(c.khatmat.first.wardEndShown(999), wardEnd);

    // وضغطة تانية على «أتممت الورد» بتقول الحقيقة: كل اللي وصلته متسجل.
    expect(c.finishTodayPortion('k1')?.status, WardStatus.nothingNew);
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
