import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/features/khatmah/logic/khatmah_controller.dart';
import 'package:ghiras/features/statistics/statistics_screen.dart';

Widget wrap(Widget child) => ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(home: child),
    );

/// دقة الإحصائيات: العدّادات ما تنقصش لما ختمة تخلص أو تتشال، ما بتتقفلش عند
/// ٦٠٤، والوقوف على صفحة مش بيتحسب قراءة، والتقدم بيحسب صفحات الختمة نفسها.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late KhatmahController controller;

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('statsacc').path);
    await Hive.openBox('settings');
    await Hive.openBox('khatmah_box');
  });

  setUp(() async {
    await Hive.box('khatmah_box').clear();
    final settings = Hive.box('settings');
    await settings.clear();
    await settings.put('ayah_bookmarks', <Map<String, dynamic>>[]);
  });

  Future<KhatmahController> boot() async {
    controller = KhatmahController();
    controller.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return controller;
  }

  int pagesTotal() =>
      Hive.box('settings').get(KhatmahController.pagesTotalKey, defaultValue: 0)
          as int;
  int wardsTotal() =>
      Hive.box('settings').get(KhatmahController.wardsTotalKey, defaultValue: 0)
          as int;

  test('«أتممت الورد» بيضيف صفحات الورد كلها والورد واحد', () async {
    await boot();
    controller.addKhatmah('ختمة جديدة', 30, wardUnit: 'juz');
    final id = controller.khatmat.first.id;
    expect(pagesTotal(), 0);

    controller.finishTodayPortion(id);
    expect(pagesTotal(), 21); // الجزء الأول = ١..٢١
    expect(wardsTotal(), 1);

    controller.finishTodayPortion(id);
    expect(pagesTotal(), 41); // + الجزء التاني ٢٢..٤١
    expect(wardsTotal(), 2);
  });

  test('التراجع بيرجّع الصفحات والورد من العدّاد', () async {
    await boot();
    controller.addKhatmah('ختمة جديدة', 30, wardUnit: 'juz');
    final id = controller.khatmat.first.id;
    controller.finishTodayPortion(id);
    expect(pagesTotal(), 21);
    controller.undoLastPortion(id);
    expect(pagesTotal(), 0);
    expect(wardsTotal(), 0);
  });

  test('الوقوف على صفحة مش بيزوّد صفحات مقروءة', () async {
    await boot();
    controller.addKhatmah('ختمة جديدة', 30, wardUnit: 'juz');
    final id = controller.khatmat.first.id;
    controller.noteReadingPosition(id, 15);
    controller.noteReadingPosition(id, 18);
    expect(pagesTotal(), 0);
    expect(controller.khatmat.first.lastSeenPage, 18);
  });

  test('العدّاد ما بينقصش لما الختمة تخلص، وختمة تانية بتزيد فوقها', () async {
    await boot();
    controller.addKhatmah('ختمة جديدة', 30, wardUnit: 'juz');
    final first = controller.khatmat.first.id;
    // ختمة كاملة: ٦٠٤ صفحة مسجلة.
    for (var p = 1; p <= 604; p++) {
      controller.updateProgress(first, p);
    }
    expect(pagesTotal(), 604);
    controller.completeKhatmah(first);
    expect(controller.khatmat, isEmpty);
    expect(pagesTotal(), 604); // ما نقصش

    controller.addKhatmah('ختمة تانية', 30, wardUnit: 'juz');
    final second = controller.khatmat.first.id;
    controller.finishTodayPortion(second);
    expect(pagesTotal(), 625); // ٦٠٤ + ٢١
  });

  test('ختمة بتدأ من جزء ٤: التقدم بيحسب صفحاتها هي', () async {
    await boot();
    controller.addKhatmah('من الجزء الرابع', 30,
        wardUnit: 'juz', startPage: 62);
    final id = controller.khatmat.first.id;
    controller.finishTodayPortion(id); // ٦٢ → ٨١
    final k = controller.khatmat.first;
    expect(k.initialPage, 62);
    expect(k.pagesRecorded, 20);
    // ٢٠ من ٥٤٣ صفحة = ٣.٦٪ ≈ ٤٪ (مش ٢٠ من ٦٠٤ = ٣٪)
    expect((k.progress * 100).round(), 4);
  });

  testWidgets('الشاشة بتعرض الأرقام التراكمية', (tester) async {
    await tester.runAsync(() async {
      await boot();
      controller.addKhatmah('ختمة جديدة', 30, wardUnit: 'juz');
      final id = controller.khatmat.first.id;
      controller.finishTodayPortion(id);
    });
    await tester.pumpWidget(wrap(const StatisticsScreen()));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pumpAndSettle();
    expect(find.text('21'), findsOneWidget); // صفحات مقروءة
    expect(find.text('1'), findsOneWidget); // أوراد مكتملة
    expect(find.text('3%'), findsOneWidget); // ٢١ من ٦٠٤
  });

  test('ختمة قديمة مكتملة بتتحسب ٦٠٤ صفحة في الأساس', () async {
    await Hive.box('settings').put('total_completed_khatmat', 2);
    await Hive.box('khatmah_box').put('khatmat_list', [
      {
        'id': 'live',
        'title': 'ختمة جارية',
        'startDate': DateTime.now().toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': 41,
        'wardUnit': 'juz',
        'readPages': [for (var p = 1; p <= 41; p++) p],
      },
    ]);
    await boot();
    expect(pagesTotal(), 604 * 2 + 41);
  });

  test('الوقوف على ٦٠٤ بصفحة واحدة مش ختمة مكتملة', () async {
    await boot();
    controller.addKhatmah('ختمة جديدة', 30, wardUnit: 'juz');
    final id = controller.khatmat.first.id;
    controller.updateProgress(id, 604); // قفزة لآخر المصحف
    expect(controller.khatmat.first.isComplete, isFalse);
    expect(controller.khatmat.first.pagesRecorded, 1);
  });

  test('الختمة اللي خلصت فعلاً بتتحسب مكتملة', () async {
    await boot();
    controller.addKhatmah('ختمة جديدة', 30, wardUnit: 'juz');
    final id = controller.khatmat.first.id;
    for (var p = 1; p <= 604; p++) {
      controller.updateProgress(id, p);
    }
    expect(controller.khatmat.first.isComplete, isTrue);
  });
}
