import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/features/khatmah/data/khatmah_model.dart';
import 'package:ghiras/features/khatmah/logic/khatmah_controller.dart';

/// شارة «متأخر X يوم»: ختمة جديدة اتعملت النهاردة ما تتعلّمش متأخرة، والتأخير
/// بيتحسب على الأيام الكاملة اللي فاتت بس.
void main() {
  KhatmahModel make({required int startedDaysAgo, required int read}) =>
      KhatmahModel(
        id: 'k1',
        title: 'ختمة',
        startDate: DateTime.now().subtract(Duration(days: startedDaysAgo)),
        durationDays: 30,
        initialPage: 1,
        lastReadPage: read == 0 ? 1 : read,
        readPages: [for (var i = 1; i <= read; i++) i],
      );

  test('ختمة جديدة اتعملت النهاردة: مش متأخرة', () {
    final m = make(startedDaysAgo: 0, read: 1);
    expect(m.pagesPerDay, 21);
    expect(m.wardsDone, 0);
    expect(m.daysBehind, 0);
    expect(m.isLagging, isFalse);
  });

  test('ختمة جديدة بلسه مفيش صفحات مسجلة: مش متأخرة', () {
    final m = make(startedDaysAgo: 0, read: 0);
    expect(m.isLagging, isFalse);
    expect(m.daysBehind, 0);
  });

  test('يوم كامل فات والورد ما اتقراش: متأخر يوم واحد', () {
    final m = make(startedDaysAgo: 1, read: 1);
    expect(m.daysBehind, 1);
    expect(m.isLagging, isTrue);
  });

  test('١٣ يوم فاتوا ووردين متسجلين: متأخر ١١ يوم', () {
    final m = make(startedDaysAgo: 13, read: 41);
    expect(m.wardsDone, 2);
    expect(m.daysBehind, 11);
  });

  test('سابق لختمته: ورد زيادة عن الجدول', () {
    final m = make(startedDaysAgo: 3, read: 105);
    expect(m.isAhead, isTrue);
    expect(m.daysAhead, greaterThan(0));
  });

  test('ماشي في المعاد: مفيش تأخير', () {
    final m = make(startedDaysAgo: 13, read: 273);
    expect(m.daysBehind, 0);
    expect(m.isLagging, isFalse);
    expect(m.isAhead, isFalse);
  });

  group('ختمة جديدة من المسار الحقيقي', () {
    setUpAll(() async {
      Hive.init(Directory.systemTemp.createTempSync('freshward').path);
      await Hive.openBox('khatmah_box');
    });

    test('أول ورد بيبدأ من صفحة ١ مش ٢', () async {
      Get.reset();
      final c = Get.put<KhatmahController>(KhatmahController(), permanent: true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      c.addKhatmah('ختمة جديدة', 30);
      final m = c.khatmat.last;
      expect(m.initialPage, 1);
      expect(m.lastReadPage, 0);
      expect(m.readPages, isEmpty);
      // الشاشة بتحسب البداية: آخر صفحة + ١، ولو مفيش قراءة تبدأ من صفحة البداية.
      final int liveStart = m.lastReadPage > 0 ? m.lastReadPage + 1 : m.initialPage;
      expect(m.wardStartShown(liveStart), 1);
      expect(m.targetPageForToday, 21);
      expect(m.isLagging, isFalse);
      Get.reset();
    });

    test('ولو بدأ من الجزء التاني: الورد يبدأ من صفحة الجزء', () async {
      Get.reset();
      final c = Get.put<KhatmahController>(KhatmahController(), permanent: true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      c.addKhatmah('ختمة جديدة', 30, startPage: 42);
      final m = c.khatmat.last;
      expect(m.lastReadPage, 41);
      expect(m.wardStartShown(m.lastReadPage + 1), 42);
      Get.reset();
    });
  });
}
