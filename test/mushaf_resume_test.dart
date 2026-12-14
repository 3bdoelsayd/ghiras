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

/// الاستئناف التلقائي: المصحف يفتح على آخر صفحة وقف عليها القارئ، جوه حدود
/// ورد النهاردة، من غير أي تقديم لصفحة بعدها. والوقوف على صفحة ما بيسجّلهاش
/// كمقروءة.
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late KhatmahController controller;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Directory(await getDatabasesPath()).createSync(recursive: true);
    await initializeDateFormatting('ar', null);
    Hive.init(Directory.systemTemp.createTempSync('resume').path);
    final settings = await Hive.openBox('settings');
    await settings.put('whats_new_seen_version', '2.0.0');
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
      <String>['QCF_P029', 'assets/fonts/v2woff/p29.ttf'],
      <String>['QCF_P030', 'assets/fonts/v2woff/p30.ttf'],
      <String>['QCF_P041', 'assets/fonts/v2woff/p41.ttf'],
    ]) {
      final loader = FontLoader(f[0])..addFont(rootBundle.load(f[1]));
      await loader.load();
    }
  });

  Future<void> pumpReader(WidgetTester tester, {bool resume = true}) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    if (!Get.isRegistered<NotificationService>()) {
      Get.put<NotificationService>(_SilentNotifications(), permanent: true);
    }
    if (!Get.isRegistered<AudioPlayer>()) {
      Get.put<AudioPlayer>(AudioPlayer(), permanent: true);
    }
    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Cairo', useMaterial3: true),
      home: MushafReader(initialPage: 22, khatmahId: 'k1', resume: resume),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1000)));
    await tester.pump(const Duration(milliseconds: 300));
  }

  double? shownPage(WidgetTester tester) {
    final pv = tester.widget<PageView>(find.byType(PageView).first);
    return pv.controller?.page;
  }

  testWidgets('يفتح على آخر صفحة وقف عليها مش على بداية الورد', (tester) async {
    final map = {
      'id': 'k1',
      'title': 'ختمة جديدة',
      'startDate': DateTime(2026, 12, 1).toIso8601String(),
      'durationDays': 30,
      'initialPage': 1,
      'lastReadPage': 21,
      'lastPortionDate': KhatmahModel.todayKey(),
      'todayWardStart': 22,
      'todayWardEnd': 41,
      'lastSeenPage': 30,
      'readPages': [for (var i = 1; i <= 21; i++) i],
    };
    await tester.runAsync(() async {
      Get.reset();
      await Hive.box('khatmah_box').put('khatmat_list', [map]);
      controller = Get.put<KhatmahController>(KhatmahController(),
          permanent: true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await QuranDatabaseService.init();
      await QuranDatabaseService.getPageLines(29);
      await QuranDatabaseService.getPageLines(30);
    });
    await pumpReader(tester);
    // صفحة ٣٠ = index ٢٩، مش ٢٢ ولا ٣١.
    expect(shownPage(tester), 29.0);
    expect(controller.khatmat.first.resumePage, 30);
  });

  testWidgets('ولو وقف عند نهاية الورد: يفتح على النهاية مش اللي بعدها',
      (tester) async {
    final map = {
      'id': 'k1',
      'title': 'ختمة جديدة',
      'startDate': DateTime(2026, 12, 1).toIso8601String(),
      'durationDays': 30,
      'initialPage': 1,
      'lastReadPage': 21,
      'lastPortionDate': KhatmahModel.todayKey(),
      'todayWardStart': 22,
      'todayWardEnd': 41,
      'lastSeenPage': 41,
      'readPages': [for (var i = 1; i <= 21; i++) i],
    };
    await tester.runAsync(() async {
      Get.reset();
      await Hive.box('khatmah_box').put('khatmat_list', [map]);
      controller = Get.put<KhatmahController>(KhatmahController(),
          permanent: true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await QuranDatabaseService.init();
      await QuranDatabaseService.getPageLines(41);
    });
    await pumpReader(tester);
    expect(shownPage(tester), 40.0);
    expect(controller.khatmat.first.resumePage, 41);
  });

  testWidgets('الوقوف على صفحة ما بيسجّلهاش مقروءة', (tester) async {
    final map = {
      'id': 'k1',
      'title': 'ختمة جديدة',
      'startDate': DateTime(2026, 12, 1).toIso8601String(),
      'durationDays': 30,
      'initialPage': 1,
      'lastReadPage': 21,
      'lastPortionDate': KhatmahModel.todayKey(),
      'todayWardStart': 22,
      'todayWardEnd': 41,
      'lastSeenPage': 30,
      'readPages': [for (var i = 1; i <= 21; i++) i],
    };
    await tester.runAsync(() async {
      Get.reset();
      await Hive.box('khatmah_box').put('khatmat_list', [map]);
      controller = Get.put<KhatmahController>(KhatmahController(),
          permanent: true);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await QuranDatabaseService.init();
      await QuranDatabaseService.getPageLines(30);
      await QuranDatabaseService.getPageLines(31);
    });
    await pumpReader(tester);
    final int readBefore = controller.khatmat.first.readPages.length;

    await tester.fling(
        find.byType(PageView).first, const Offset(-400, 0), 1200);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump(const Duration(milliseconds: 300));

    expect(controller.khatmat.first.lastSeenPage, 31);
    expect(controller.khatmat.first.readPages.contains(31), isFalse);
    expect(controller.khatmat.first.readPages.length, readBefore);
    // وما بيدفعش الورد لصفحة بعدها.
    expect(controller.khatmat.first.lastReadPage, 21);
  });
}
