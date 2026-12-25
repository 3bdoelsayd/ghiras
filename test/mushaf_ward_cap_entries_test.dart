import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:just_audio/just_audio.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:ghiras/core/services/notification_service.dart';
import 'package:ghiras/features/khatmah/data/khatmah_model.dart';
import 'package:ghiras/features/khatmah/logic/khatmah_controller.dart';
import 'package:ghiras/features/quran/data/quran_database_service.dart';
import 'package:ghiras/features/quran/mushaf_reader.dart';

/// مداخل المصحف اللي **مش** جلسة ختمة (فهرس السور، الأجزاء، آخر قراءة،
/// /mushaf) قراءة حرة: بتفتح الصفحة اللي اتطلبت بالظبط، من غير قفل عند نهاية
/// ورد النهاردة، ومن غير ما تلمس الختمة.
///
///   • قفل ورد النهاردة جوه جلسة الختمة (بـ khatmahId) → test/khatmah_reader_wardcap_test.dart
///   • المداخل الحرة (الفهرس / آخر قراءة) → هنا
class _SilentNotifications extends NotificationService {
  @override
  void onInit() {}
  @override
  Future<void> init() async {}
  @override
  Future<void> requestFullPermissions() async {}
  @override
  Future<void> checkBatteryOptimization() async {}
  @override
  Future<void> updateScheduledNotifications() async {}
  @override
  Future<void> cancelNotification(int id) async {}
  @override
  Future<void> showInstantNotification(String title, String body) async {}
}

const int wardStart = 22;
const int wardEnd = 41;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late KhatmahController controller;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Directory(await getDatabasesPath()).createSync(recursive: true);
    await initializeDateFormatting('ar', null);
    Hive.init(Directory.systemTemp.createTempSync('entrycaps').path);
    final settings = await Hive.openBox('settings');
    await settings.put('whats_new_seen_version', '2.0.1');
    await settings.put('useManualLocation', true);
    await settings.put('manualLat', 30.0444);
    await settings.put('manualLng', 31.2357);
    await Hive.openBox('khatmah_box');

    final icons = FontLoader('MaterialIcons')
      ..addFont(File(
              '/downloads/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
          .readAsBytes()
          .then((List<int> b) => ByteData.view(Uint8List.fromList(b).buffer)));
    await icons.load();
    for (final f in <List<String>>[
      <String>['Cairo', 'assets/fonts/Cairo-Regular.ttf'],
      <String>['Cairo', 'assets/fonts/Cairo-Bold.ttf'],
      <String>['AmiriQuran', 'assets/fonts/AmiriQuran-Regular.ttf'],
      <String>['Taha', 'assets/fonts/taha.ttf'],
      <String>['me', 'assets/fonts/me_quran.ttf'],
      <String>['UthmanicHafs13', 'assets/fonts/UthmanicHafs1 Ver13.otf'],
      <String>['qaloon', 'assets/fonts/qaloon.ttf'],
      <String>['QCF_P041', 'assets/fonts/v2woff/p41.ttf'],
      <String>['QCF_P050', 'assets/fonts/v2woff/p50.ttf'],
      <String>['QCF_P060', 'assets/fonts/v2woff/p60.ttf'],
    ]) {
      final loader = FontLoader(f[0])..addFont(rootBundle.load(f[1]));
      await loader.load();
    }
  });

  setUp(() async {
    if (!Get.isRegistered<NotificationService>()) {
      Get.put<NotificationService>(_SilentNotifications(), permanent: true);
    }
    if (!Get.isRegistered<AudioPlayer>()) {
      Get.put<AudioPlayer>(AudioPlayer(), permanent: true);
    }
  });

  /// ختمة شغالة، ورد النهاردة اتسجل من ٢٢ إلى ٤١.
  Map<String, dynamic> wardToday() => {
        'id': 'k1',
        'title': 'ختمة جديدة',
        'startDate': DateTime(2026, 12, 1).toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': wardEnd,
        'lastPortionDate': KhatmahModel.todayKey(),
        'todayWardStart': wardStart,
        'todayWardEnd': wardEnd,
        'readPages': [for (var i = 1; i <= wardEnd; i++) i],
      };

  /// ختمة شغالة، ورد النهاردة لسه ما اتسجلش (هدفه ٤١).
  Map<String, dynamic> wardNotRecorded() => {
        'id': 'k1',
        'title': 'ختمة جديدة',
        'startDate': DateTime(2026, 12, 1).toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': 21,
        'lastPortionDate': null,
        'readPages': [for (var i = 1; i <= 21; i++) i],
      };

  Future<void> pumpReader(WidgetTester tester, int initialPage,
      {String? khatmahId, bool resume = false}) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Cairo', useMaterial3: true),
      home: MushafReader(
          initialPage: initialPage, khatmahId: khatmahId, resume: resume),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1200)));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> seed(WidgetTester tester, Map<String, dynamic> map,
      {int? lastQuranPage}) async {
    await tester.runAsync(() async {
      if (lastQuranPage != null) {
        await Hive.box('settings').put('last_quran_page', lastQuranPage);
      }
      await Hive.box('khatmah_box').put('khatmat_list', [map]);
      if (Get.isRegistered<KhatmahController>()) {
        Get.delete<KhatmahController>(force: true);
      }
      controller = Get.put<KhatmahController>(KhatmahController(),
          permanent: true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await QuranDatabaseService.init();
      for (final p in [1, 21, 41, 50, 60]) {
        await QuranDatabaseService.getPageLines(p);
      }
    });
  }

  testWidgets('فهرس السور (/mushaf/50): بيفتح السورة نفسها مش صفحة الختمة',
      (tester) async {
    await seed(tester, wardToday());
    // فهرس السور بيروح للصفحة اللي فيها السورة — هنا ٥٠، بعد نهاية الورد.
    await pumpReader(tester, 50);

    final pageView = tester.widget<PageView>(find.byType(PageView).first);
    expect(pageView.childrenDelegate.estimatedChildCount, 604,
        reason: 'الفهرس قراءة حرة: مفيش قفل عند نهاية ورد النهاردة');
    expect(find.textContaining('صفحة 50'), findsOneWidget);
    expect(find.textContaining('صفحة 41'), findsNothing);
  });

  testWidgets('قراءة سورة من الفهرس ما بتلمسش الختمة', (tester) async {
    await seed(tester, wardToday());
    await tester.runAsync(() async {
      await Hive.box('settings').put(KhatmahController.pagesTotalKey, 41);
    });
    final int readBefore = controller.khatmat.first.readPages.length;

    await pumpReader(tester, 50);
    // نقلب لصفحة ٥١ كمان، وبعدها نرجع. (مفيش pumpAndSettle: القارئ فيه
    // حاجات بتفضل شغالة فالتقليب ما بيستقرّش.)
    await tester.fling(
        find.byType(PageView).first, const Offset(-400, 0), 1200);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump(const Duration(milliseconds: 400));

    expect(controller.khatmat.first.lastSeenPage, isNull,
        reason: 'موقع الختمة ما بيتحركش من قراءة سورة برّه الختمة');
    expect(controller.khatmat.first.lastReadPage, wardEnd);
    expect(controller.khatmat.first.readPages.contains(50), isFalse);
    expect(controller.khatmat.first.readPages.contains(51), isFalse);
    expect(controller.khatmat.first.readPages.length, readBefore);
    expect(controller.khatmat.first.todayWardEnd, wardEnd);

    // وعدّاد «صفحات مقروءة» بيزيد بالصفحة اللي اتقلبت (٥١)، والختمة زي ما هي.
    expect(Hive.box('settings').get(KhatmahController.pagesTotalKey), 42,
        reason: 'القراءة الحرة بتتسجل في الإحصائيات');

    // ونفس الصفحة تاني في نفس اليوم ما بتتعدّش مرتين.
    expect(controller.noteFreeReadingPage(51), isFalse);
    expect(Hive.box('settings').get(KhatmahController.pagesTotalKey), 42);
  });

  testWidgets('«متابعة آخر قراءة» (صفحة ٦٠): بتفتح ٦٠ مش حد الورد',
      (tester) async {
    await seed(tester, wardToday());
    await pumpReader(tester, 60);

    final pageView = tester.widget<PageView>(find.byType(PageView).first);
    expect(pageView.childrenDelegate.estimatedChildCount, 604);
    expect(find.textContaining('صفحة 60'), findsOneWidget);
    expect(find.textContaining('صفحة 41'), findsNothing);
  });

  testWidgets('ورد النهاردة لسه ما اتسجلش: الفهرس برضه مفتوح لآخر المصحف',
      (tester) async {
    await seed(tester, wardNotRecorded());
    await pumpReader(tester, 50);

    final pageView = tester.widget<PageView>(find.byType(PageView).first);
    expect(pageView.childrenDelegate.estimatedChildCount, 604);
    expect(find.textContaining('صفحة 50'), findsOneWidget);
  });

  testWidgets('مفيش ختمة شغالة: المصحف مفتوح لآخره (٦٠٤)', (tester) async {
    await tester.runAsync(() async {
      await Hive.box('khatmah_box').put('khatmat_list', []);
      if (Get.isRegistered<KhatmahController>()) {
        Get.delete<KhatmahController>(force: true);
      }
      controller = Get.put<KhatmahController>(KhatmahController(),
          permanent: true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await QuranDatabaseService.init();
      await QuranDatabaseService.getPageLines(50);
    });
    await pumpReader(tester, 50);

    final pageView = tester.widget<PageView>(find.byType(PageView).first);
    expect(pageView.childrenDelegate.estimatedChildCount, 604);
    expect(find.textContaining('صفحة 50'), findsOneWidget);
  });
}
