import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ghiras/core/models/moshaf.dart';
import 'package:ghiras/core/models/reciter.dart';
import 'package:ghiras/core/services/notification_service.dart';
import 'package:ghiras/features/quran/logic/quran_download_controller.dart';
import 'package:ghiras/features/quran/views/reciter_surah_list_page.dart';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = File(p).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

class _StubNotificationService extends NotificationService {
  @override
  void onInit() {
    // من غير تهيئة الإشعارات: الشاشة مش محتاجاها في الاختبار.
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFont('Cairo', ['assets/fonts/Cairo-Regular.ttf', 'assets/fonts/Cairo-Bold.ttf']);
    await _loadFont('AmiriQuran', ['assets/fonts/AmiriQuran-Regular.ttf']);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final dir = Directory.systemTemp.createTempSync('ghiras_hive2');
    Hive.init(dir.path);
    await Hive.openBox('settings');
    messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'),
        (call) async => Directory.systemTemp.path);
    messenger.setMockMethodCallHandler(
        const MethodChannel('flutter_timezone'), (call) async => 'Africa/Cairo');
    messenger.setMockMethodCallHandler(
        const MethodChannel('dexterous.com/flutter/local_notifications'),
        (call) async => true);
    messenger.setMockMethodCallHandler(
        const MethodChannel('flutter.baseflow.com/permission_handler'),
        (call) async => 1);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    if (!Get.isRegistered<NotificationService>()) {
      Get.put<NotificationService>(_StubNotificationService());
    }
    if (!Get.isRegistered<QuranDownloadController>()) {
      Get.put<QuranDownloadController>(QuranDownloadController());
    }
    Hive.box('settings')
        .put('أحمد بن علي العجمي photo url', 'https://example.com/x.jpg');
  });

  final reciter = Reciter.fromJson({
    'id': 1,
    'name': 'أحمد بن علي العجمي',
    'letter': 'أ',
    'moshaf': [],
  });
  final moshaf = Moshaf.fromJson({
    'id': 1,
    'name': 'حفص عن عاصم - مرتل',
    'server': 'https://server8.mp3quran.net/ajm/',
    'surah_total': 114,
    'moshaf_type': 0,
    'surah_list': List.generate(114, (i) => i + 1).join(','),
  });
  final suwar = List.generate(114, (i) => {'id': i + 1, 'name': 'سورة ${i + 1}'});

  Future<void> pumpPage(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => RecitersSurahListPage(
            reciter: reciter,
            mushaf: moshaf,
            jsonData: suwar,
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  const sizes = {
    'tablet_landscape': Size(1280, 800),
    'tablet_portrait': Size(800, 1280),
    'phone': Size(412, 915),
  };

  for (final entry in sizes.entries) {
    testWidgets('surah list layout ${entry.key}', (tester) async {
      await pumpPage(tester, entry.value);
      await expectLater(
        find.byType(RecitersSurahListPage),
        matchesGoldenFile('goldens/surahlist_${entry.key}.png'),
      );
    });
  }
}
