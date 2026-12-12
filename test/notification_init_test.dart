import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/core/services/notification_service.dart';

/// التهيئة بتخلص دايماً حتى لو بلجن الإشعارات مش موجود (زي الاختبار أو نسخة
/// ديسكتوب). قبل كده `main()` كان بيستنى `init()` للأبد والتطبيق يقف على
/// شاشة البداية.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('notif').path);
    await Hive.openBox('settings');
  });

  test('init() بتخلص حتى لو التهيئة فشلت', () async {
    final service = NotificationService();
    // onInit بتبدأ التهيئة. مش بنستناها، زي main.
    service.onInit();
    await service.init().timeout(const Duration(seconds: 5));
    // مفيش بلجن هنا، فمفيش تهيئة ناجحة — بس ما فيش تعليق.
    expect(service.isReady, isFalse);
  });

  test('retryInit() بتعيد المحاولة من غير ما ترمي', () async {
    final service = NotificationService();
    service.onInit();
    await service.init().timeout(const Duration(seconds: 5));
    await service.retryInit().timeout(const Duration(seconds: 5));
    expect(service.isReady, isFalse);
  });

  test('الخدمة بتتسجل في Get وبتتهيأ من جديد في كل تشغيل', () async {
    if (Get.isRegistered<NotificationService>()) {
      Get.delete<NotificationService>(force: true);
    }
    Get.put(NotificationService(), permanent: true);
    await Get.find<NotificationService>()
        .init()
        .timeout(const Duration(seconds: 5));
    expect(Get.find<NotificationService>(), isNotNull);
  });
}
