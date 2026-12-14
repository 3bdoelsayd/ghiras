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

  late String khatmahId;

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    Directory(await getDatabasesPath()).createSync(recursive: true);
    await initializeDateFormatting('ar', null);
    Hive.init(Directory.systemTemp.createTempSync('khatmahread').path);

    final settings = await Hive.openBox('settings');
    await settings.put('whats_new_seen_version', '2.0.1');
    await settings.put('useManualLocation', true);
    await settings.put('manualLat', 30.0444);
    await settings.put('manualLng', 31.2357);

    final box = await Hive.openBox('khatmah_box');
    khatmahId = 'k1';
    await box.put('khatmat_list', [
      {
        'id': khatmahId,
        'title': 'ختمة جديدة',
        'startDate': DateTime(2026, 12, 1).toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': 49,
        'lastPortionDate': null,
        'readPages': <int>[for (var i = 1; i <= 49; i++) i],
      }
    ]);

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
      <String>['QCF_P050', 'assets/fonts/v2woff/p50.ttf'],
    ]) {
      final loader = FontLoader(f[0])..addFont(rootBundle.load(f[1]));
      await loader.load();
    }
  });

  testWidgets('زر «أتممت القراءة» جوه المصحف بيسجّل الصفحة', (tester) async {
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

    // الاختبار اللي قبله بيغيّر محتوى الصندوق، فبنعيد تهيئة ختمة k1 هنا.
    await tester.runAsync(() async {
      final k1 = {
        'id': khatmahId,
        'title': 'ختمة جديدة',
        'startDate': DateTime(2026, 12, 1).toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': 49,
        'lastPortionDate': null,
        'readPages': <int>[for (var i = 1; i <= 49; i++) i],
      };
      await Hive.box('khatmah_box').put('khatmat_list', [k1]);
      controller.khatmat
        ..clear()
        ..add(KhatmahModel.fromMap(k1));
    });

    await tester.runAsync(() async {
      await QuranDatabaseService.init();
      await QuranDatabaseService.getPageLines(50);
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });

    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Cairo', useMaterial3: true),
      home: MushafReader(initialPage: 50, khatmahId: khatmahId),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1500)));
    await tester.pump(const Duration(milliseconds: 400));

    // ignore: avoid_print
    print('DEBUG khatmat=${controller.khatmat.length} '
        'readPages=${controller.khatmat.isEmpty ? -1 : controller.khatmat.first.readPages.length} '
        'lastRead=${controller.khatmat.isEmpty ? -1 : controller.khatmat.first.lastReadPage}');

    final button = find.text('أتممت القراءة');
    // ignore: avoid_print
    print('DEBUG button found: ${button.evaluate().length}');
    expect(button, findsWidgets);
    await tester.tap(button.first);
    await tester.pump(const Duration(milliseconds: 300));

    final box = Hive.box('khatmah_box');
    final list = box.get('khatmat_list') as List;
    final map = Map<String, dynamic>.from(list.first as Map);
    final read = List<int>.from(map['readPages'] as List);
    // ignore: avoid_print
    print('DEBUG after tap: readPages=${read.length} has50=${read.contains(50)} '
        'lastReadPage=${map['lastReadPage']} lastPortionDate=${map['lastPortionDate']}');
    expect(read.contains(50), isTrue);
  });
}
