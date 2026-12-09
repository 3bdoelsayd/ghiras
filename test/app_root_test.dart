import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ghiras/main.dart';
import 'package:ghiras/core/theme/theme_controller.dart';
import 'package:ghiras/core/services/notification_service.dart';
import 'package:ghiras/features/quran/logic/player_bar_bloc/player_bar_bloc.dart';
import 'package:ghiras/features/quran/logic/player_bloc/player_bloc_bloc.dart';
import 'package:ghiras/features/quran/logic/quran_page_player/quran_page_player_bloc.dart';
import 'package:ghiras/features/home/splash_screen.dart';

class _StubNotificationService extends NotificationService {
  @override
  void onInit() {
    // من غير تهيئة الإشعارات في الاختبار.
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final dir = Directory.systemTemp.createTempSync('ghiras_root');
    Hive.init(dir.path);
    await Hive.openBox('settings');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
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
    messenger.setMockMethodCallHandler(
        const MethodChannel('flutter_native_splash'), (call) async => null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    playerbarBloc = PlayerBarBloc();
    playerPageBloc = PlayerBlocBloc();
    quranPagePlayerBloc = QuranPagePlayerBloc();
    if (!Get.isRegistered<ThemeController>()) {
      Get.put(ThemeController(), permanent: true);
    }
    if (!Get.isRegistered<NotificationService>()) {
      Get.put<NotificationService>(_StubNotificationService(), permanent: true);
    }
  });

  testWidgets('جذر التطبيق بيبني من غير Directionality error', (tester) async {
    // ده اللي كان بيوقع الصفحة الحمراء: ويدجت فوق MaterialApp من غير اتجاه.
    await tester.runAsync(() async {
      await tester.pumpWidget(const GhirasApp());
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('تغيير المظهر بيعرض شاشة البداية وبيرجع من غير استثناء',
      (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const GhirasApp());
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();

      final controller = Get.find<ThemeController>();
      const restartSplash = ValueKey('restart-splash');
      expect(find.byKey(restartSplash), findsNothing);

      controller.setModeAndRestart(ThemeMode.dark);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await tester.pump();
      expect(find.byKey(restartSplash), findsOneWidget);
      // الغلاف بيبقى شاشة البداية بتاعة التطبيق نفسها، مش شاشة من عندنا.
      expect(find.byType(SplashScreen), findsWidgets);
      expect(controller.mode.value, ThemeMode.dark);

      await Future<void>.delayed(const Duration(milliseconds: 900));
      await tester.pump();
      expect(find.byKey(restartSplash), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
