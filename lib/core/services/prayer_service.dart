import 'dart:async';
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'location_service.dart';
import 'notification_service.dart';
import '../../features/widgets/home_widget_service.dart';

class PrayerService extends GetxController {
  final _settingsBox = Hive.box('settings');
  
  Timer? _pollTimer;

  /// وقت ثابت للاختبارات: المواقيت والعداد بيتحسبوا عليه بدل الوقت الحقيقي،
  /// عشان لقطات الشاشة (الجولدنس) ما تتغيرش مع اليوم والساعة.
  DateTime? fixedNow;

  DateTime get _now => fixedNow ?? DateTime.now();

  var prayerTimes = Rxn<PrayerTimes>();
  var nextPrayerName = ''.obs;
  var timeToNextPrayer = ''.obs;
  var currentCity = 'جاري تحديد الموقع...'.obs; 
  var isLoading = true.obs;

  @override
  void onInit() {
    super.onInit();
    updateSettings();
  }

  @override
  void onClose() {
    _pollTimer?.cancel();
    _pollTimer = null;
    super.onClose();
  }

  Future<void> updateSettings() async {
    try {
      isLoading.value = true;

      bool useManual = _settingsBox.get('useManualLocation', defaultValue: false);
      double? lat;
      double? lng;
      String? cityName;

      if (useManual) {
        lat = _settingsBox.get('manualLat');
        lng = _settingsBox.get('manualLng');
        cityName = _settingsBox.get('manualCity');
        // المستخدم اختار «يدوي» بس مفيش إحداثيات محفوظة: نجيبها بالـ GPS
        // بدل ما نقع على القاهرة في صمت.
        if (lat == null || lng == null) useManual = false;
      }

      if (!useManual) {
        lat = _settingsBox.get('lastLat');
        lng = _settingsBox.get('lastLng');
        cityName = _settingsBox.get('lastCity');

        final DateTime? fixedAt = DateTime.tryParse(
            (_settingsBox.get('lastFixedAt', defaultValue: '') as String?) ?? '');
        // الموقع المحفوظ ليه صلاحية: بعدها بنحاول نقراه من جديد بدل ما
        // المواقيت تفضل على إحداثيات قديمة.
        if (lat == null || lng == null || LocationService.isStale(fixedAt)) {
          final outcome = await LocationService.locate();
          if (outcome.ok) {
            final place = outcome.place!;
            lat = place.lat;
            lng = place.lng;
            cityName = place.label;
            _settingsBox.put('lastLat', lat);
            _settingsBox.put('lastLng', lng);
            _settingsBox.put('lastCity', cityName);
            _settingsBox.put('lastFixedAt', DateTime.now().toIso8601String());
          } else if (lat == null || lng == null) {
            // مفيش إذن ومفيش إحداثيات محفوظة: بنفضل على القاهرة، بس
            // الاسم بيقول إنها مش موقع المستخدم الحقيقي.
            lat = 30.0444;
            lng = 31.2357;
            cityName = 'القاهرة (موقع افتراضي)';
          }
        }
      }

      currentCity.value = cityName ?? 'القاهرة (موقع افتراضي)';
      await _calculatePrayerTimes(lat!, lng!);
      _updateNextPrayer();
    } catch (e) {
      debugPrint("Prayer Update Error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  // إضافة دالة لتحديث الموقع يدوياً إذا رغب المستخدم (مثلاً عند السفر)
  Future<void> refreshLocation() async {
    _settingsBox.delete('lastLat');
    _settingsBox.delete('lastLng');
    _settingsBox.delete('lastCity');
    _settingsBox.delete('lastFixedAt');
    await updateSettings();
  }

  Future<void> _calculatePrayerTimes(double lat, double lng) async {
    final coordinates = Coordinates(lat, lng);
    
    String methodKey = _settingsBox.get('calculationMethod', defaultValue: "muslim_world_league");
    CalculationMethod method = _getCalculationMethod(methodKey);
    final params = method.getParameters();
    
    String madhabKey = _settingsBox.get('madhab', defaultValue: "shafi");
    params.madhab = madhabKey == "hanafi" ? Madhab.hanafi : Madhab.shafi;

    params.adjustments.fajr = _settingsBox.get('fajrOffset', defaultValue: 0);
    params.adjustments.sunrise = _settingsBox.get('sunriseOffset', defaultValue: 0);
    params.adjustments.dhuhr = _settingsBox.get('dhuhrOffset', defaultValue: 0);
    params.adjustments.asr = _settingsBox.get('asrOffset', defaultValue: 0);
    params.adjustments.maghrib = _settingsBox.get('maghribOffset', defaultValue: 0);
    params.adjustments.isha = _settingsBox.get('ishaOffset', defaultValue: 0);

    final date = DateComponents.from(_now);
    prayerTimes.value = PrayerTimes(coordinates, date, params);

    // إلغاء كافة الإشعارات القديمة وإعادة جدولتها بشكل متسلسل مع انتظار التنفيذ
    await _rescheduleAllNotifications();
  }

  Future<void> _rescheduleAllNotifications() async {
    // الإشعارات لو وقعت (بلجن مش متسجل، صلاحية مرفوضة، أو خطأ منصة) المواقيت
    // لازم تفضل تتحدّث. الخطأ بيتسجل بس، والواجهة بتقول للمستخدم إن
    // الإشعارات متوقفة.
    try {
      final notificationService = Get.find<NotificationService>();

      // إلغاء الإشعارات القديمة بشكل متسلسل
      for (int i = 0; i <= 7; i++) {
        final date = DateTime.now().add(Duration(days: i));
        final int dayOfYear = _getDayOfYear(date);
        for (int prayerIndex = 0; prayerIndex < 5; prayerIndex++) {
          final int notificationId = (dayOfYear * 10) + prayerIndex;
          await notificationService.cancelNotification(notificationId);
        }
      }

      // انتظار انتهاء الحذف قبل بدء الجدولة الجديدة
      await _scheduleAthanNotifications();
    } catch (e) {
      debugPrint("Prayer notifications skipped: $e");
    }
  }

  CalculationMethod _getCalculationMethod(String key) {
    switch (key) {
      case "egyptian": return CalculationMethod.egyptian;
      case "umm_al_qura": return CalculationMethod.umm_al_qura;
      case "karachi": return CalculationMethod.karachi;
      case "north_america": return CalculationMethod.north_america;
      case "dubai": return CalculationMethod.dubai;
      case "kuwait": return CalculationMethod.kuwait;
      case "qatar": return CalculationMethod.qatar;
      case "singapore": return CalculationMethod.singapore;
      case "tehran": return CalculationMethod.tehran;
      case "turkey": return CalculationMethod.turkey;
      default: return CalculationMethod.muslim_world_league;
    }
  }

  Future<void> _scheduleAthanNotifications() async {
    if (prayerTimes.value == null) return;
    
    final notificationService = Get.find<NotificationService>();
    final box = Hive.box('settings');

    // التأكد من أن المستخدم مفعل خاصية مواقيت الصلاة بشكل عام
    if (!(box.get('shouldUsePrayerTimes', defaultValue: true))) return;

    debugPrint("Starting Adhan scheduling...");

    // جدولة أذان لمدة 5 أيام قادمة (تقليل المدة لزيادة الثبات)
    for (int i = 0; i <= 5; i++) {
      final date = DateTime.now().add(Duration(days: i));
      final coordinates = prayerTimes.value!.coordinates;
      final params = prayerTimes.value!.calculationParameters;
      
      final times = PrayerTimes(
        coordinates, 
        DateComponents.from(date), 
        params
      );

      final Map<String, DateTime> adhans = {
        'الفجر': times.fajr,
        'الظهر': times.dhuhr,
        'العصر': times.asr,
        'المغرب': times.maghrib,
        'العشاء': times.isha,
      };

      int prayerIndex = 0;
      for (var entry in adhans.entries) {
        final name = entry.key;
        final time = entry.value;
        
        bool isEnabled = box.get('athan_$name', defaultValue: true);
        
        if (isEnabled && time.isAfter(DateTime.now())) {
          final int dayOfYear = _getDayOfYear(date);
          final int notificationId = (dayOfYear * 100) + (date.month * 10) + prayerIndex; // معرف أكثر تميزاً
          
          await notificationService.scheduleNotification(
            id: notificationId,
            title: 'حان الآن موعد صلاة $name',
            body: 'حي على الصلاة، حي على الفلاح',
            scheduledDate: time,
            sound: 'azan',
          );
        }
        prayerIndex++;
      }
    }
    debugPrint("Adhan scheduling completed.");
  }

  int _getDayOfYear(DateTime date) {
    return date.difference(DateTime(date.year, 1, 1)).inDays + 1;
  }

  // متغير لمنع تكرار تشغيل الأذان في نفس الدقيقة
  String _lastPlayedPrayerMinute = "";

  void _updateNextPrayer() {
    if (prayerTimes.value == null) return;

    final now = _now;
    final next = prayerTimes.value!.nextPrayer();
    
    // التحقق التلقائي إذا حان وقت أي صلاة الآن لتشغيل الأذان كاملاً داخل التطبيق
    final currentPrayer = prayerTimes.value!.currentPrayer();
    if (currentPrayer != Prayer.none && currentPrayer != Prayer.sunrise) {
      final prayerTime = prayerTimes.value!.timeForPrayer(currentPrayer);
      if (prayerTime != null) {
        final diffInMinutes = now.difference(prayerTime).inMinutes;
        final currentMinuteStr = "${now.year}-${now.month}-${now.day}-${now.hour}-${now.minute}";
        
        // إذا كنا في نفس دقيقة الصلاة ولم نقم بتشغيله بعد
        if (diffInMinutes == 0 && _lastPlayedPrayerMinute != currentMinuteStr) {
          final arabicName = _getArabicName(currentPrayer);
          final box = Hive.box('settings');
          bool isEnabled = box.get('athan_$arabicName', defaultValue: true);
          bool usePrayerTimes = box.get('shouldUsePrayerTimes', defaultValue: true);
          
          if (isEnabled && usePrayerTimes) {
            _lastPlayedPrayerMinute = currentMinuteStr;
            _playFullLocalAzan();
          }
        }
      }
    }

    if (next == Prayer.none) {
      nextPrayerName.value = "الفجر";
    } else {
      nextPrayerName.value = _getArabicName(next);
      final nextTime = prayerTimes.value!.timeForPrayer(next)!;
      final diff = nextTime.difference(now);
      timeToNextPrayer.value = _formatDuration(diff);
    }

    // تحديث Home Widget بمواقيت الصلاة
    _updatePrayerWidget();
    // تحديث Widget العداد التنازلي
    _updateCountdownWidget();

    // مؤقت قابل للإلغاء بدل Future.delayed: كان بيفضل شغال للأبد حتى بعد ما
    // الخدمة تتقفل (وبيسيب تايمر معلّق في الاختبارات).
    _pollTimer?.cancel();
    _pollTimer = Timer(const Duration(seconds: 20), _updateNextPrayer);
  }

  // تحديث widget مواقيت الصلاة
  Future<void> _updatePrayerWidget() async {
    if (prayerTimes.value == null) return;

    try {
      final times = prayerTimes.value!;
      final fajr = _formatTime(times.fajr);
      final dhuhr = _formatTime(times.dhuhr);
      final asr = _formatTime(times.asr);
      final maghrib = _formatTime(times.maghrib);
      final isha = _formatTime(times.isha);

      // حساب وقت الصلاة القادمة الفعلي
      final now = DateTime.now();
      final next = times.nextPrayer();
      String nextPrayerTimeFormatted = '';
      
      if (next != Prayer.none) {
        final nextTime = times.timeForPrayer(next);
        if (nextTime != null) {
          nextPrayerTimeFormatted = _formatTime(nextTime);
        }
      }

      await HomeWidgetService.updatePrayerTimesWidget(
        nextPrayer: nextPrayerName.value,
        nextPrayerTime: nextPrayerTimeFormatted,
        allPrayers: {
          'fajr': fajr,
          'dhuhr': dhuhr,
          'asr': asr,
          'maghrib': maghrib,
          'isha': isha,
        },
      );
    } catch (e) {
      debugPrint('Error updating prayer widget: $e');
    }
  }

  // تنسيق الوقت بنظام 12 ساعة
  String _formatTime(DateTime time) {
    int hour = time.hour;
    final minute = time.minute.toString().padLeft(2, '0');
    String period = 'ص';
    
    if (hour >= 12) {
      period = 'م';
      if (hour > 12) {
        hour = hour - 12;
      }
    }
    if (hour == 0) {
      hour = 12;
    }
    
    return '$hour:$minute $period';
  }

  // تحديث widget العداد التنازلي
  Future<void> _updateCountdownWidget() async {
    if (prayerTimes.value == null) return;

    try {
      await HomeWidgetService.updatePrayerCountdownWidget(
        nextPrayer: nextPrayerName.value,
        countdown: timeToNextPrayer.value,
      );
    } catch (e) {
      debugPrint('Error updating countdown widget: $e');
    }
  }

  // دالة تشغيل الأذان الكامل من ملفات الـ assets
  void _playFullLocalAzan() async {
    try {
      final audioPlayerInstance = Get.find<AudioPlayer>(); // استخدام الـ AudioPlayer المشترك المسجل في GetX
      await audioPlayerInstance.stop();
      await audioPlayerInstance.setAudioSource(
        AudioSource.uri(
          Uri.parse("asset:///assets/audio/azan.mp3"),
          tag: const MediaItem(
            id: 'live_azan_ios',
            album: 'صوت الأذان',
            title: 'صلاة الفريضة',
            artist: 'تطبيق غراس',
          ),
        ),
      );
      await audioPlayerInstance.play();
    } catch (e) {
      debugPrint("Error playing foreground local azan: $e");
    }
  }

  String _getArabicName(Prayer prayer) {
    switch (prayer) {
      case Prayer.fajr: return "الفجر";
      case Prayer.sunrise: return "الشروق";
      case Prayer.dhuhr: return "الظهر";
      case Prayer.asr: return "العصر";
      case Prayer.maghrib: return "المغرب";
      case Prayer.isha: return "العشاء";
      default: return "";
    }
  }

  String _formatDuration(Duration d) {
    String hours = d.inHours.toString().padLeft(2, '0');
    String minutes = (d.inMinutes % 60).toString().padLeft(2, '0');
    return "$hours:$minutes";
  }

  void toggleAthan(String prayerName) {
    final box = Hive.box('settings');
    bool currentStatus = box.get('athan_$prayerName', defaultValue: true);
    box.put('athan_$prayerName', !currentStatus);
    
    Get.snackbar(
      'تنبيه',
      'تم ${!currentStatus ? 'تفعيل' : 'إيقاف'} صوت أذان $prayerName',
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: !currentStatus ? Colors.green.withOpacity(0.7) : Colors.red.withOpacity(0.7),
      colorText: Colors.white,
    );

    _scheduleAthanNotifications();
  }

  // دالة لتجربة الأذان فوراً للتأكد من عمل الصوت والإشعارات
  Future<void> testAthan() async {
    final notificationService = Get.find<NotificationService>();
    final testTime = DateTime.now().add(const Duration(seconds: 2));
    
    // تشغيل الأذان الصوتي كاملاً فوراً للتجربة السريعة داخل التطبيق
    _playFullLocalAzan();

    await notificationService.scheduleNotification(
      id: 999,
      title: 'تجربة الأذان الجديد (V8)',
      body: 'إذا سمعت هذا الصوت، فإن الأذان يعمل بنظام الإشعارات الجديد بنجاح',
      scheduledDate: testTime,
      sound: 'azan',
    );
    
    Get.snackbar(
      'تجربة الأذان',
      'تم إطلاق صوت الأذان كاملاً الآن، وسيصلك إشعار منبثق للتأكيد',
      snackPosition: SnackPosition.TOP,
      backgroundColor: Colors.blue.withValues(alpha: 0.7),
      colorText: Colors.white,
      duration: const Duration(seconds: 5),
    );
  }
}
