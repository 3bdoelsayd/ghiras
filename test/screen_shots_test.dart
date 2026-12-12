import 'dart:math';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/core/services/prayer_service.dart';
import 'package:ghiras/core/services/notification_service.dart';
import 'package:ghiras/features/athkar/athkar_screen.dart';
import 'package:ghiras/features/tasbeeh/views/tasbeeh_screen.dart';
import 'package:ghiras/features/prayer/prayer_screen.dart';
import 'package:ghiras/features/home/home_screen.dart';
import 'package:ghiras/features/quran/quran_home_screen.dart';
import 'package:ghiras/features/quran/logic/mushaf_controller.dart';
import 'package:ghiras/features/quran/logic/quran_download_controller.dart';
import 'package:ghiras/shared/widgets/dua_card.dart';

/// خدمة إشعارات ساكتة: الشاشات بتحتاجها موجودة، ومفيش بلاتفورم في الاختبار.
class _SilentNotifications extends NotificationService {
  // مفيش بلجن إشعارات في flutter_test، فأي ميثود بتلمس البلجن لازم تتعمل
  // override هنا بدل ما تنفّذ الحقيقي وترمي.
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

/// لقطات نظيفة لشاشات التطبيق (من غير فريم موبايل) للاستخدام في الإعلان.
/// `flutter test --update-goldens test/screen_shots_test.dart`
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // شاشة القرآن بتفتح قاعدة بيانات sqflite: في الاختبار لازم factory.
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // الخدمة بتنسخ ملفات assets/db لمجلد قواعد البيانات، فلازم يكون موجود.
    Directory(await getDatabasesPath()).createSync(recursive: true);
    // نصوص التواريخ والأوقات العربية.
    await initializeDateFormatting('ar', null);
    Hive.init(Directory.systemTemp.createTempSync('shots').path);
    final box = await Hive.openBox('settings');
    // كارت «الجديد في التحديث» ما يظهرش في اللقطات: بنعلّمه إنه اتشاف.
    await box.put('whats_new_seen_version', '2.0.0');
    // موقع يدوي محفوظ عشان مواقيت الصلاة تتحسب من غير نت ولا GPS.
    await box.put('useManualLocation', true);
    await box.put('manualLat', 30.0444);
    await box.put('manualLng', 31.2357);
    await box.put('manualCity', 'القاهرة');
    final icons = FontLoader('MaterialIcons')
      ..addFont(File('/downloads/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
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
    ]) {
      final loader = FontLoader(f[0])..addFont(rootBundle.load(f[1]));
      await loader.load();
    }
  });

  Future<void> shot(WidgetTester tester, Widget screen, String name,
      {int waitMs = 400}) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Cairo', useMaterial3: true),
      home: screen,
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
        () => Future<void>.delayed(Duration(milliseconds: waitMs)));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('مواقيت الصلاة', (tester) async {
    if (!Get.isRegistered<NotificationService>()) {
      Get.put<NotificationService>(_SilentNotifications(), permanent: true);
    }
    // الوقت بيتثبت قبل ما الخدمة تتهيّأ، عشان أول حساب يبقى عليه هو كمان.
    if (!Get.isRegistered<PrayerService>()) {
      Get.put<PrayerService>(
          PrayerService()..fixedNow = DateTime(2026, 12, 12, 14, 0));
    } else {
      Get.find<PrayerService>().fixedNow = DateTime(2026, 12, 12, 14, 0);
      await tester.runAsync(() => Get.find<PrayerService>().updateSettings());
    }
    // الخدمة بتعمل مؤقت تحديث كل ٢٠ ثانية؛ بنقفلها في آخر الاختبار عشان ما
    // يفضلش تايمر معلّق.
    addTearDown(() {
      if (Get.isRegistered<PrayerService>()) {
        Get.delete<PrayerService>(force: true);
      }
    });
    await shot(tester,
        PrayerScreen(today: DateTime(2026, 12, 12)), 'shot_prayer',
        waitMs: 1500);
  });

  testWidgets('الأذكار', (tester) async {
    await shot(tester, const AthkarScreen(), 'shot_athkar');
  });

  testWidgets('المسبحة', (tester) async {
    await shot(tester, const TasbeehScreen(), 'shot_tasbeeh');
  });

  testWidgets('القرآن', (tester) async {
    if (!Get.isRegistered<NotificationService>()) {
      Get.put<NotificationService>(_SilentNotifications(), permanent: true);
    }
    if (!Get.isRegistered<MushafController>()) Get.put(MushafController());
    if (!Get.isRegistered<QuranDownloadController>()) Get.put(QuranDownloadController());
    await shot(tester, const QuranHomeScreen(), 'shot_quran');
  });

  testWidgets('بطاقة الدعاء', (tester) async {
    await shot(tester, const Scaffold(body: Center(child: DuaCard())), 'shot_dua');
  });

  testWidgets('الهوم', (tester) async {
    if (!Get.isRegistered<NotificationService>()) {
      Get.put<NotificationService>(_SilentNotifications(), permanent: true);
    }
    if (!Get.isRegistered<PrayerService>()) {
      Get.put<PrayerService>(
          PrayerService()..fixedNow = DateTime(2026, 12, 12, 14, 0));
    } else {
      Get.find<PrayerService>().fixedNow = DateTime(2026, 12, 12, 14, 0);
      await tester.runAsync(() => Get.find<PrayerService>().updateSettings());
    }
    addTearDown(() {
      if (Get.isRegistered<PrayerService>()) {
        Get.delete<PrayerService>(force: true);
      }
    });
    await shot(tester,
        HomeScreen(random: Random(7), now: DateTime(2026, 12, 12, 14, 0)),
        'shot_home',
        waitMs: 1500);
  });
}
