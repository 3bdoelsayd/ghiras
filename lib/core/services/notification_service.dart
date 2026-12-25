import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../features/reminders/logic/zekr_audio.dart';
import '../../features/reminders/logic/zekr_schedule.dart';
import '../../features/reminders/models/zekr_reminder_settings.dart';

// معالج خارجي للضغط على الإشعارات في الخلفية (مطلوب لبعض الأنظمة)
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse details) {
  debugPrint("Background notification tapped: ${details.id}");
}

class NotificationService extends GetxService {
  final FlutterLocalNotificationsPlugin _notificationsPlugin = FlutterLocalNotificationsPlugin();
  final _settingsBox = Hive.box('settings');
  Completer<void> _initCompleter = Completer<void>();

  /// التهيئة نجحت؟ لو لأ، الإشعارات مش هتشتغل والواجهة بتقول للمستخدم.
  bool _ready = false;
  bool get isReady => _ready;

  /// فيه محاولة تهيئة شغالة دلوقتي.
  bool _running = false;

  @override
  void onInit() {
    super.onInit();
    // نبدأ التهيئة ولكن لا ننتظرها هنا لأن GetX لا يدعم await في onInit
    _initNotifications();
  }

  /// بتستنى أول محاولة تهيئة. بتخلص دايماً — نجحت أو فشلت — عشان التطبيق
  /// ما يعلّقش على شاشة البداية لو الإشعارات وقعت.
  Future<void> init() async {
    if (_initCompleter.isCompleted) return;
    return _initCompleter.future;
  }

  /// محاولة تانية جوه نفس الجلسة (بعد فشل التهيئة). بتتنادى لما المستخدم
  /// يفتح إعدادات الإشعارات أو يدوس «فعّل الإشعارات».
  /// جدول صلوات النهاردة موجود فعلاً؟ بيتسأل بعد أول frame عشان ما نعيدش
  /// جدولة كل الإشعارات مع كل فتح للتطبيق.
  Future<bool> hasScheduleForToday() async {
    if (!_ready) return false;
    try {
      final pending = await _notificationsPlugin.pendingNotificationRequests();
      final ids = pending.map((p) => p.id).toSet();
      final now = DateTime.now();
      final int dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays + 1;
      for (int prayerIndex = 0; prayerIndex < 5; prayerIndex++) {
        final int id = (dayOfYear * 100) + (now.month * 10) + prayerIndex;
        if (!ids.contains(id)) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> retryInit() async {
    if (_ready || _running) return;
    if (_initCompleter.isCompleted) _initCompleter = Completer<void>();
    await _initNotifications();
  }

  Future<void> _initNotifications() async {
    if (kIsWeb) {
      _ready = true;
      if (!_initCompleter.isCompleted) _initCompleter.complete();
      return;
    }
    if (_running) return;
    if (_ready) {
      if (!_initCompleter.isCompleted) _initCompleter.complete();
      return;
    }
    _running = true;

    try {
      tz_data.initializeTimeZones();
      
      final String timeZoneName = await FlutterTimezone.getLocalTimezone().timeout(
        const Duration(seconds: 2),
        onTimeout: () => 'Africa/Cairo',
      );
      tz.setLocalLocation(tz.getLocation(timeZoneName));
    } catch (e) {
      debugPrint("Could not set local timezone: $e");
      try {
        tz.setLocalLocation(tz.getLocation('Africa/Cairo'));
      } catch (_) {}
    }

    const AndroidNotificationChannel dailyChannel = AndroidNotificationChannel(
      'daily_reminders', 
      'تذكيرات الأذكار والورد', 
      importance: Importance.max, 
      playSound: true, 
      enableVibration: true,
    );

    const AndroidNotificationChannel prayerChannel = AndroidNotificationChannel(
      'prayer_v8', // النسخة الثامنة لضمان العمل كإشعار عادي
      'الأذان وتنبيهات الصلاة',
      description: 'إشعارات مواقيت الصلاة مع صوت الأذان كامل',
      importance: Importance.max,
      playSound: true,
      sound: RawResourceAndroidNotificationSound('azan'),
      enableVibration: true,
      audioAttributesUsage: AudioAttributesUsage.notification,
    );

    try {
      final androidImplementation = _notificationsPlugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

      await androidImplementation?.createNotificationChannel(dailyChannel);
      await androidImplementation?.createNotificationChannel(prayerChannel);

      const AndroidInitializationSettings initializationSettingsAndroid =
          // أيقونة شريط الحالة لازم أحادية اللون: أيقونة التطبيق الملوّنة
          // بتطلع مربع أبيض في الشريط، والافتراضي في فلاتر كان شعار فلاتر.
          AndroidInitializationSettings('@drawable/ic_stat_ghiras');

      const DarwinInitializationSettings initializationSettingsDarwin =
          DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
        defaultPresentAlert: true,
        defaultPresentSound: true,
        defaultPresentBadge: true,
      );

      const InitializationSettings initializationSettings = InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: initializationSettingsDarwin,
      );

      await _notificationsPlugin.initialize(
        initializationSettings,
        onDidReceiveNotificationResponse: (details) {},
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );

      // 2. طلب الصلاحيات والتحقق من البطارية (فقط للأندرويد، أو بشكل آمن لـ iOS)
      if (Platform.isAndroid) {
        await requestFullPermissions();
        await checkBatteryOptimization();
      } else if (Platform.isIOS) {
        // الصلاحيات تطلب تلقائياً بواسطة DarwinInitializationSettings عند الـ initialize
        // نطلب هنا صلاحية الموقع فقط لضمان عمل مواقيت الصلاة بدقة
        await Permission.locationWhenInUse.request();
      }
      _ready = true;
    } catch (e) {
      // أي فشل في الإشعارات بيتسجل وخلاص: التطبيق بيكمّل من غيره، والمستخدم
      // بيشوف في الإعدادات إن الإشعارات متوقفة وزرار يفتح إعدادات النظام.
      debugPrint('Notification init failed: $e');
    } finally {
      _running = false;
      // الكومبليتر بيتكمل في الحالتين: من غيره main() كان بيفضل مستني
      // للأبد والتطبيق يقف على شاشة البداية.
      if (!_initCompleter.isCompleted) _initCompleter.complete();
    }

    if (_ready) {
      try {
        updateScheduledNotifications();
      } catch (e) {
        debugPrint('Notification scheduling failed: $e');
      }
    }
  }

  /// بتظبط المنطقة الزمنية من جديد وتعيد جدولة الإشعارات. بتتنادى لما
  /// المستخدم يسافر لبلد بتوقيت مختلف: tz بتتظبط مرة واحدة وقت التهيئة،
  /// فمن غير كده الأذان بيفضل على توقيت البلد القديم.
  Future<void> applyTimeZone() async {
    if (kIsWeb) return;
    try {
      tz_data.initializeTimeZones();
      final name = await FlutterTimezone.getLocalTimezone().timeout(
        const Duration(seconds: 2),
        onTimeout: () => 'Africa/Cairo',
      );
      tz.setLocalLocation(tz.getLocation(name));
    } catch (e) {
      debugPrint('Could not update local timezone: $e');
      return;
    }
    if (!_ready) {
      await retryInit();
    }
    try {
      await updateScheduledNotifications();
    } catch (e) {
      debugPrint('Notification reschedule failed: $e');
    }
  }

  /// بتفتح إعدادات إشعارات التطبيق في النظام، وبترجع true لو الصلاحية بقت
  /// مفعّلة بعدها. بتستخدمها الواجهة لما النظام يرفض يسأل تاني.
  Future<bool> openNotificationSettings() async {
    try {
      await openAppSettings();
    } catch (e) {
      debugPrint('Could not open app settings: $e');
    }
    try {
      return (await Permission.notification.status).isGranted;
    } catch (_) {
      return false;
    }
  }

  Future<void> checkBatteryOptimization() async {
    if (!Platform.isAndroid) return;
    if (await Permission.ignoreBatteryOptimizations.isDenied) {
      Get.defaultDialog(
        title: "تنبيه هام للأذان",
        middleText: "لضمان عمل الأذان في الخلفية، يرجى استثناء التطبيق من 'تحسين البطارية'.",
        textConfirm: "تفعيل الآن",
        textCancel: "لاحقاً",
        confirmTextColor: Colors.white,
        onConfirm: () async {
          Get.back();
          await Permission.ignoreBatteryOptimizations.request();
        },
      );
    }
  }

  /// بيطلب الصلاحيات اللي التذكير محتاجها، وبيرجّع هل الإشعارات مسموحة.
  ///
  /// أندرويد: نفس [requestFullPermissions] (إشعارات + منبهات دقيقة).
  /// آي أو إس: طلب التنبيه والصوت والبادج. لو المستخدم رفض قبل كده،
  /// آي أو إس ما بتوريش السؤال تاني وبترجّع الرفض، والحالة في التطبيق
  /// بتفضل مفعّلة عشان لو فعّل الإشعارات بعدين من إعدادات النظام تشتغل.
  Future<bool> requestZekrPermissions() async {
    if (Platform.isAndroid) {
      await requestFullPermissions();
      return true;
    }
    if (Platform.isIOS) {
      final iosPlugin = _notificationsPlugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await iosPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    return false;
  }

  Future<void> requestFullPermissions() async {
    if (!Platform.isAndroid) return;
    // 1. صلاحية الإشعارات (لأندرويد 13+)
    PermissionStatus status = await Permission.notification.status;
    if (!status.isGranted) {
      status = await Permission.notification.request();
    }

    // 2. صلاحية التنبيهات الدقيقة (لأندرويد 12+)
    if (await Permission.scheduleExactAlarm.isDenied) {
      await Permission.scheduleExactAlarm.request();
    }
    
    final androidPlugin = _notificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    
    if (androidPlugin != null) {
      final bool? hasPermission = await androidPlugin.canScheduleExactNotifications();
      if (hasPermission == false) {
        // تنبيه المستخدم بضرورة تفعيل المنبهات الدقيقة
        Get.defaultDialog(
          title: "تنبيه هام",
          middleText: "لكي يعمل الأذان في وقته بدقة، يرجى تفعيل خيار 'المنبهات والتذكيرات' للتطبيق من الإعدادات.",
          textConfirm: "ذهاب للإعدادات",
          textCancel: "لاحقاً",
          confirmTextColor: Colors.white,
          onConfirm: () async {
            Get.back();
            await openAppSettings();
          },
        );
      }
    }

    // 3. تجاهل تحسين البطارية
    if (await Permission.ignoreBatteryOptimizations.isDenied) {
      await Permission.ignoreBatteryOptimizations.request();
    }
  }

  Future<void> updateScheduledNotifications() async {
    // إلغاء التنبيهات الخاصة بالأذكار فقط (IDs 1-4) بدلاً من cancelAll
    await _notificationsPlugin.cancel(1);
    await _notificationsPlugin.cancel(2);
    await _notificationsPlugin.cancel(3);
    await _notificationsPlugin.cancel(4);

    // جلب الإعدادات من Hive
    final bool morningEnabled = _settingsBox.get('morningEnabled', defaultValue: true);
    final bool eveningEnabled = _settingsBox.get('eveningEnabled', defaultValue: true);
    final bool quranEnabled = _settingsBox.get('quranReminderEnabled', defaultValue: true);

    final morningHour = _settingsBox.get('morningHour', defaultValue: 7);
    final morningMinute = _settingsBox.get('morningMinute', defaultValue: 0);
    final eveningHour = _settingsBox.get('eveningHour', defaultValue: 17);
    final eveningMinute = _settingsBox.get('eveningMinute', defaultValue: 30);

    if (morningEnabled) {
      await scheduleDailyNotification(
        id: 1,
        title: 'أذكار الصباح',
        body: 'نور يومك بذكر الله.. حان وقت أذكار الصباح ☀️',
        hour: morningHour,
        minute: morningMinute,
      );
    }

    if (eveningEnabled) {
      await scheduleDailyNotification(
        id: 2,
        title: 'أذكار المساء',
        body: 'حصن نفسك واستعن بالله.. حان وقت أذكار المساء 🌙',
        hour: eveningHour,
        minute: eveningMinute,
      );
    }

    if (quranEnabled) {
      await scheduleDailyNotification(
        id: 3,
        title: 'ورد القرآن اليومي',
        body: 'لا تهجر مصحفك.. خصص وقتاً لوردك اليومي الآن 📖',
        hour: 21,
        minute: 0,
      );
    }
    
    // تذكير بسورة الكهف يوم الجمعة
    await scheduleWeeklyNotification(
      id: 4,
      title: 'سورة الكهف',
      body: 'نورٌ ما بين الجمعتين.. لا تنسَ قراءة سورة الكهف اليوم ✨',
      day: DateTime.friday,
      hour: 10,
      minute: 0,
    );
  }

  Future<void> scheduleWeeklyNotification({
    required int id,
    required String title,
    required String body,
    required int day,
    required int hour,
    required int minute,
  }) async {
    await _notificationsPlugin.zonedSchedule(
      id,
      title,
      body,
      _nextInstanceOfDayTime(day, hour, minute),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'weekly_reminders',
          'التذكيرات الأسبوعية',
          channelDescription: 'إشعارات أسبوعية (سورة الكهف)',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
    );
  }

  tz.TZDateTime _nextInstanceOfDayTime(int day, int hour, int minute) {
    tz.TZDateTime scheduledDate = _nextInstanceOfTime(hour, minute);
    while (scheduledDate.weekday != day) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  Future<void> scheduleDailyNotification({
    required int id,
    required String title,
    required String body,
    required int hour,
    required int minute,
  }) async {
    final timeStr = "${hour > 12 ? hour - 12 : (hour == 0 ? 12 : hour)}:${minute.toString().padLeft(2, '0')} ${hour >= 12 ? 'م' : 'ص'}";

    await _notificationsPlugin.zonedSchedule(
      id,
      "$title $timeStr",
      body,
      _nextInstanceOfTime(hour, minute),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_reminders',
          'التذكيرات اليومية',
          channelDescription: 'إشعارات يومية للأذكار والورد',
          importance: Importance.max,
          priority: Priority.max,
          largeIcon: DrawableResourceAndroidBitmap('@mipmap/launcher_icon'),
          showWhen: true,
          category: AndroidNotificationCategory.reminder,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduledDate =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduledDate.isBefore(now)) {
      scheduledDate = scheduledDate.add(const Duration(days: 1));
    }
    return scheduledDate;
  }

  Future<void> showInstantNotification(String title, String body) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'instant_notifications',
      'إشعارات فورية',
      importance: Importance.max,
      priority: Priority.high,
    );
    const NotificationDetails platformChannelSpecifics =
        NotificationDetails(android: androidPlatformChannelSpecifics);
    await _notificationsPlugin.show(0, title, body, platformChannelSpecifics);
  }

  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? sound,
  }) async {
    try {
      // التأكد من أن التاريخ في المستقبل
      if (scheduledDate.isBefore(DateTime.now())) return;

      final tzDate = tz.TZDateTime.from(scheduledDate, tz.local);

      await _notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        tzDate,
        NotificationDetails(
          android: AndroidNotificationDetails(
            'prayer_v8',
            'الأذان وتنبيهات الصلاة',
            channelDescription: 'إشعارات مواقيت الصلاة مع صوت الأذان كامل',
            importance: Importance.max,
            priority: Priority.max,
            playSound: true,
            sound: RawResourceAndroidNotificationSound('azan'),
            showWhen: true,
            category: AndroidNotificationCategory.event, // تم التغيير لـ event كونه إشعار عادي
            styleInformation: BigTextStyleInformation(body),
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            sound: 'azan_ios.mp3', // استخدام ملف الصوت المخصص المكون من 15 ثانية والمتوافق مع شروط iOS
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      debugPrint("Successfully scheduled notification $id for $tzDate");
    } catch (e) {
      debugPrint("Notification Scheduling Error for ID $id: $e");
    }
  }

  Future<void> showDownloadNotification({
    required int id,
    required String title,
    required String body,
    required int progress,
    bool isCompleted = false,
  }) async {
    final AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'download_progress',
      'تحميل السور',
      channelDescription: 'إشعارات تقدم تحميل سور القرآن',
      importance: Importance.low,
      priority: Priority.low,
      onlyAlertOnce: true,
      showProgress: true,
      maxProgress: 100,
      progress: progress,
      ongoing: !isCompleted,
      autoCancel: isCompleted,
    );
    final NotificationDetails platformChannelSpecifics =
        NotificationDetails(android: androidPlatformChannelSpecifics);
    await _notificationsPlugin.show(id, title, body, platformChannelSpecifics);
  }

  Future<void> cancelNotification(int id) async {
    await _notificationsPlugin.cancel(id);
  }

  // ================== تذكير الذكر: الصلاة على النبي والتسبيح ==================

  /// بيجدول تذكيرات الذكر من الأول: بيلغي القديم، وبينشئ قناة إشعارات لكل
  /// (قارئ، ذكر) عشان كل تذكير يطلع بصوت الذكر بتاعه زي الأذان، وبعدين
  /// بيحط إشعار يومي متكرر لكل موعد.
  Future<void> updateZekrReminders(ZekrReminderSettings settings) async {
    await cancelZekrReminders();
    if (!settings.enabled) return;

    for (final slot in buildZekrSlots(settings)) {
      await _ensureZekrChannel(settings.reciter, slot.item);
      await _scheduleZekrSlot(settings, slot);
    }
  }

  /// بيلغي كل تذكيرات الذكر المحجوزة.
  Future<void> cancelZekrReminders() async {
    for (final id in allZekrNotificationIds) {
      await _notificationsPlugin.cancel(id);
    }
  }

  /// إشعار واحد دلوقتي بنفس شكل التذكير الحقيقي، لتجربته من الإعدادات.
  Future<void> showZekrReminderNow(ZekrReminderSettings settings) async {
    final slot = zekrSlotForMinuteOfDay(settings, _minuteOfDayNow());
    await _ensureZekrChannel(settings.reciter, slot.item);
    await _notificationsPlugin.show(
      zekrTestNotificationId,
      slot.item.label,
      slot.item.body,
      _zekrNotificationDetails(settings.reciter, slot.item),
    );
  }

  /// صوت القناة بيثبت عند إنشائها، فلو الصوت اتغيّر لازم
  /// [ZekrAudio.channelVersion] يزيد عشان قناة جديدة تتعمل.
  Future<void> _ensureZekrChannel(ZekrReciter reciter, ZekrItem item) async {
    final androidPlugin = _notificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (androidPlugin == null) return;

    await _deleteLegacyZekrChannels(androidPlugin);

    final rawSound = ZekrAudio.rawSoundName(reciter, item);
    await androidPlugin.createNotificationChannel(
      AndroidNotificationChannel(
        ZekrAudio.channelId(reciter, item),
        ZekrAudio.channelName(item),
        description: ZekrAudio.channelDescription(reciter, item),
        importance: Importance.max,
        playSound: true,
        // null = نغمة الإشعار الافتراضية بتاعة التليفون: البلجن بيحوّلها لـ
        // RingtoneManager.getDefaultUri(TYPE_NOTIFICATION).
        sound: rawSound == null ? null : RawResourceAndroidNotificationSound(rawSound),
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.notification,
      ),
    );
  }

  /// قنوات النسخة الأولى بتتشال مرة واحدة، عشان مايفضلش عنده قناتين لنفس
  /// التذكير في إعدادات الإشعارات. حذف قناة مش موجودة مش بيعمل حاجة.
  static bool _legacyZekrChannelsDeleted = false;

  Future<void> _deleteLegacyZekrChannels(
    AndroidFlutterLocalNotificationsPlugin androidPlugin,
  ) async {
    if (_legacyZekrChannelsDeleted) return;
    _legacyZekrChannelsDeleted = true;
    for (final channelId in ZekrAudio.legacyChannelIds) {
      try {
        await androidPlugin.deleteNotificationChannel(channelId);
      } catch (error) {
        debugPrint('Zekr: تعذّر حذف القناة القديمة $channelId - $error');
      }
    }
  }

  Future<void> _scheduleZekrSlot(
    ZekrReminderSettings settings,
    ZekrSlot slot,
  ) async {
    try {
      await _notificationsPlugin.zonedSchedule(
        zekrNotificationId(slot.index),
        slot.item.label,
        slot.item.body,
        _nextInstanceOfTime(slot.hour, slot.minute),
        _zekrNotificationDetails(settings.reciter, slot.item),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      debugPrint("Zekr reminder scheduling error for slot ${slot.index}: $e");
    }
  }

  NotificationDetails _zekrNotificationDetails(
    ZekrReciter reciter,
    ZekrItem item,
  ) {
    final rawSound = ZekrAudio.rawSoundName(reciter, item);
    return NotificationDetails(
      android: AndroidNotificationDetails(
        ZekrAudio.channelId(reciter, item),
        ZekrAudio.channelName(item),
        channelDescription: ZekrAudio.channelDescription(reciter, item),
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        // null = نغمة الإشعار الافتراضية (زي قناة التذكير نفسها)
        sound: rawSound == null ? null : RawResourceAndroidNotificationSound(rawSound),
        enableVibration: true,
        category: AndroidNotificationCategory.reminder,
        styleInformation: BigTextStyleInformation(item.body),
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        sound: ZekrAudio.iOSSoundName(reciter, item),
      ),
    );
  }

  int _minuteOfDayNow() {
    final now = tz.TZDateTime.now(tz.local);
    return now.hour * 60 + now.minute;
  }
}
