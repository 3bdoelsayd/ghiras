import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:ghiras/features/khatmah/data/khatmah_model.dart';
import 'package:ghiras/features/khatmah/logic/khatmah_controller.dart';

/// وحدة الورد (جزء / حزب / صفحات) وعدّاد الأوراد السابقة والقادمة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await initializeDateFormatting('ar', null);
    Hive.init(Directory.systemTemp.createTempSync('wardunits').path);
    await Hive.openBox('settings');
  });

  Future<KhatmahController> seed(Map<String, dynamic> map) async {
    final box = await Hive.openBox('khatmah_box');
    await box.clear();
    await box.put('khatmat_list', [map]);
    final c = KhatmahController();
    c.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return c;
  }

  Map<String, dynamic> mapWith(String unit, {int lastReadPage = 0}) => {
        'id': 'k1',
        'title': 'ختمة جديدة',
        'startDate': DateTime.now().toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': lastReadPage,
        'lastPortionDate': null,
        'wardUnit': unit,
        'readPages': [for (var i = 1; i <= lastReadPage; i++) i],
      };

  test('ختمة جديدة افتراضياً بالجزء: ٣٠ ورد، الأول ١→٢١', () async {
    final c = await seed(mapWith('juz'));
    final k = c.khatmat.first;
    expect(k.totalWards, 30);
    expect(k.wardsPerDay, 1);
    expect(k.dailyWardLabel, '1 جزء/يوم');
    expect(k.wardUnitLabel, 'جزء');
    expect(k.currentWard, (1, 21));
    expect(k.wardsDone, 0);
    expect(k.wardsRemaining, 29);
    expect(k.targetPageForToday, 21);
  });

  test('الضغط بيفتح الجزء اللي بعده بحدوده الحقيقية', () async {
    final c = await seed(mapWith('juz'));
    final first = c.finishTodayPortion('k1')!;
    expect(first.start, 1);
    expect(first.end, 21);
    expect(first.nextStart, 22);
    expect(first.nextEnd, 41);
    final k = c.khatmat.first;
    expect(k.wardsDone, 1);
    expect(k.wardsRemaining, 28);
    expect(k.targetPageForToday, 41);

    final second = c.finishTodayPortion('k1')!;
    expect(second.start, 22);
    expect(second.end, 41);
    expect(second.nextStart, 42);
    expect(second.nextEnd, 61);
  });

  test('حزب: ٦٠ ورد، الأول ١→١١', () async {
    final c = await seed(mapWith('hizb'));
    final k = c.khatmat.first;
    expect(k.totalWards, 60);
    expect(k.wardsPerDay, 2);
    expect(k.dailyWardLabel, '2 حزب/يوم');
    expect(k.currentWard, (1, 11));
    final first = c.finishTodayPortion('k1')!;
    expect(first.start, 1);
    expect(first.end, 11);
    expect(first.nextStart, 12);
    expect(first.nextEnd, 21);
  });

  test('صفحات: الورد بيقسم المدة على الصفحات', () async {
    final c = await seed(mapWith('page'));
    final k = c.khatmat.first;
    expect(k.totalWards, 30);
    expect(k.pagesPerDay, 21);
    expect(k.dailyWardLabel, '21 ص/يوم');
    expect(k.currentWard, (1, 21));
  });

  test('العدّاد بيتحرك مع القراءة، والختمة القديمة بتفضل صفحات', () async {
    final c = await seed({
      'id': 'k1',
      'title': 'قديمة',
      'startDate': DateTime.now().toIso8601String(),
      'durationDays': 30,
      'initialPage': 1,
      'lastReadPage': 41,
      'readPages': [for (var i = 1; i <= 41; i++) i],
    });
    final k = c.khatmat.first;
    // مفيش wardUnit في الخريطة: بتتعامل صفحات زي الأول.
    expect(k.wardUnit, 'page');
    expect(k.wardsDone, 2);
    expect(k.wardsRemaining, 27);
  });

  test('سابق للختمة لما يخلص ورد زيادة عن أيامه', () async {
    final m = KhatmahModel(
      id: 'k2',
      title: 'ختمة',
      startDate: DateTime.now().subtract(const Duration(days: 2)),
      durationDays: 30,
      initialPage: 1,
      lastReadPage: 81,
      wardUnit: 'juz',
      readPages: [for (var i = 1; i <= 81; i++) i],
    );
    expect(m.wardsDone, 4);
    expect(m.scheduleDays, 2);
    expect(m.isAhead, isTrue);
    expect(m.daysAhead, 2);
    expect(m.isLagging, isFalse);
  });
}
