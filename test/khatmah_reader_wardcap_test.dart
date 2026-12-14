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

/// القفل عند نهاية ورد النهاردة: المصحف بيوقف عند حصة اليوم، وبكرة بيتفتح
/// ورد جديد لوحده. مفيش ٦٠٥ ومفيش شاشة حمرا.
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

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Directory(await getDatabasesPath()).createSync(recursive: true);
    await initializeDateFormatting('ar', null);
    Hive.init(Directory.systemTemp.createTempSync('readerunlock').path);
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
      <String>['QCF_P041', 'assets/fonts/v2woff/p41.ttf'],
      <String>['QCF_P042', 'assets/fonts/v2woff/p42.ttf'],
    ]) {
      final loader = FontLoader(f[0])..addFont(rootBundle.load(f[1]));
      await loader.load();
    }
  });

  testWidgets('المصحف بيوقف عند نهاية ورد النهاردة ومفيش تسجيل بعدها',
      (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 915 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    if (!Get.isRegistered<NotificationService>()) {
      Get.put<NotificationService>(_SilentNotifications(), permanent: true);
    }
    if (!Get.isRegistered<AudioPlayer>()) {
      Get.put<AudioPlayer>(AudioPlayer(), permanent: true);
    }
    final controller = Get.put<KhatmahController>(KhatmahController(),
        permanent: true);

    // ورد النهاردة اتسجل خلاص والوقوف على ٤١.
    await tester.runAsync(() async {
      await Hive.box('khatmah_box').put('khatmat_list', [
        {
          'id': 'k2',
          'title': 'ختمة جديدة',
          'startDate': DateTime(2026, 12, 1).toIso8601String(),
          'durationDays': 30,
          'initialPage': 1,
          'lastReadPage': 41,
          'lastPortionDate': KhatmahModel.todayKey(),
          'todayWardStart': 22,
          'todayWardEnd': 41,
          'readPages': [for (var i = 1; i <= 41; i++) i],
        }
      ]);
      controller.khatmat.clear();
      controller.khatmat.addAll([
        KhatmahModel.fromMap({
          'id': 'k2',
          'title': 'ختمة جديدة',
          'startDate': DateTime(2026, 12, 1).toIso8601String(),
          'durationDays': 30,
          'initialPage': 1,
          'lastReadPage': 41,
          'lastPortionDate': KhatmahModel.todayKey(),
          'todayWardStart': 22,
          'todayWardEnd': 41,
          'readPages': [for (var i = 1; i <= 41; i++) i],
        })
      ]);
      await QuranDatabaseService.init();
      await QuranDatabaseService.getPageLines(41);
      await QuranDatabaseService.getPageLines(42);
    });

    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Cairo', useMaterial3: true),
      home: const MushafReader(initialPage: 41, khatmahId: 'k2'),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1200)));
    await tester.pump(const Duration(milliseconds: 400));

    // المصحف مقفول عند نهاية ورد النهاردة (٤١)، مش ٦٠٤ ومش ٦٠٥.
    final pageView = tester.widget<PageView>(find.byType(PageView).first);
    expect(pageView.childrenDelegate.estimatedChildCount, 41);

    // ومحاولة السحب بعد النهاية ما بتوصلش لصفحة ٤٢ وما بتسجلهاش.
    await tester.fling(
        find.byType(PageView).first, const Offset(-400, 0), 1200);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump(const Duration(milliseconds: 300));

    expect(controller.khatmat.first.readPages.contains(42), isFalse,
        reason: 'بعد نهاية الورد النهاردة مفيش تسجيل');
    expect(controller.khatmat.first.lastReadPage, 41);
    // وورد النهاردة فضل ثابت.
    expect(controller.khatmat.first.todayWardEnd, 41);
  });

}
