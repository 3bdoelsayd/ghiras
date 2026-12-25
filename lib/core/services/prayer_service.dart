import 'dart:async';
import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'location_gateway.dart';
import 'location_service.dart';
import 'notification_service.dart';
import '../../features/widgets/home_widget_service.dart';

class PrayerService extends GetxController with WidgetsBindingObserver {
  PrayerService({LocationGateway? gateway})
      : _gateway = gateway ?? const DeviceLocationGateway();

  final LocationGateway _gateway;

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

  /// آخر مكان معروف والموقع متقفل: المواقيت عليه بس محتاجة تنبيه.
  var placeStale = false.obs;

  /// «موقع يدوي» مختار من غير إحداثيات: لازم يختار مكانه على الخريطة.
  var manualNeedsPick = false.obs;

  /// أقل مدة بين محاولتين لتتبع السفر (من غير تتبع مستمر).
  static const Duration travelThrottle = Duration(minutes: 30);

  /// أقل مسافة تعتبر سفر (٥٠ كم).
  static const double travelDistanceMeters = 50000;

  /// قراءة أدق من كده بس نعتد بيها (٥ كم).
  static const double maxUsefulAccuracyMeters = 5000;

  DateTime? _lastTravelAttempt;

  /// إحداثيات افتراضية (القاهرة) لما ما فيش أي موقع محفوظ: المواقيت تتعرض
  /// فورًا بدل ما الشاشة تستنى GPS.
  static const double _defaultLat = 30.0444;
  static const double _defaultLng = 31.2357;
  static const String _defaultCityLabel = 'القاهرة (موقع افتراضي)';

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    // أول frame ما بيستناش GPS ولا إشعارات: كل شغل الموقع والإشعارات بيتحرك
    // بعد ما الشاشة تترسم، عشان الإقلاع ما يتعلّقش لو GPS بطيء أو مرفوض.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(startup());
    });
  }

  /// شغل الإقلاع: المواقيت تتعرض فورًا من آخر موقع محفوظ (أو القاهرة لو
  /// مفيش)، وبعدين قراءة موقع جديدة وتتبّع السفر وجدول إشعارات النهاردة —
  /// كل ده برّه مسار أول frame.
  Future<void> startup() async {
    await updateSettings();
    await followTravel();
    await _ensureTodaySchedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) followTravel();
  }

  @override
  void onClose() {
    _pollTimer?.cancel();
    _pollTimer = null;
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  Future<void> updateSettings() async {
    try {
      isLoading.value = true;

      final bool useManual =
          _settingsBox.get('useManualLocation', defaultValue: false);
      double? lat;
      double? lng;
      String? cityName;
      bool needsFix = false;

      if (useManual) {
        lat = _settingsBox.get('manualLat');
        lng = _settingsBox.get('manualLng');
        cityName = _settingsBox.get('manualCity');
        // «يدوي» من غير إحداثيات: مفيش أي طلب صلاحية. بنفضل على آخر مكان
        // معروف وبنقول للمستخدم يختار مكانه على الخريطة.
        manualNeedsPick.value = lat == null || lng == null;
        if (manualNeedsPick.value) {
          lat = _settingsBox.get('lastLat') ?? _defaultLat;
          lng = _settingsBox.get('lastLng') ?? _defaultLng;
          cityName = _settingsBox.get('lastCity') ?? _defaultCityLabel;
        }
      } else {
        manualNeedsPick.value = false;
        lat = _settingsBox.get('lastLat');
        lng = _settingsBox.get('lastLng');
        cityName = _settingsBox.get('lastCity');

        final DateTime? fixedAt = DateTime.tryParse(
            (_settingsBox.get('lastFixedAt', defaultValue: '') as String?) ?? '');
        // الموقع المحفوظ ليه صلاحية: لو قديم أو مش موجود، بنعرض المواقيت
        // بيه برضه فورًا (أو بالقاهرة لو مفيش)، والقراءة الجديدة بتيجي بعد
        // أول frame — الإقلاع ما بيستناش GPS أبدًا.
        needsFix =
            lat == null || lng == null || LocationService.isStale(fixedAt);
        if (lat == null || lng == null) {
          lat = _defaultLat;
          lng = _defaultLng;
          cityName = cityName ?? _defaultCityLabel;
          placeStale.value = true;
        }
      }

      currentCity.value = cityName ?? _defaultCityLabel;
      // فورًا: من غير GPS ومن غير إعادة جدولة إشعارات.
      final double resolvedLat = lat ?? _defaultLat;
      final double resolvedLng = lng ?? _defaultLng;
      await _calculatePrayerTimes(resolvedLat, resolvedLng, reschedule: false);
      _updateNextPrayer();
      isLoading.value = false;

      if (needsFix) {
        await _refreshFix();
      }
    } catch (e) {
      debugPrint("Prayer Update Error: $e");
    } finally {
      isLoading.value = false;
    }
  }

  /// قراءة موقع جديدة: بتتنادى بعد أول frame (أو لما المستخدم يطلب تحديث)،
  /// مش على مسار الإقلاع. بتحدّث المكان والاسم والمواقيت، وبعدها بس بتتأكد
  /// من جدول إشعارات النهاردة.
  Future<bool> _refreshFix() async {
    if (_settingsBox.get('useManualLocation', defaultValue: false) == true) {
      return false;
    }
    final now = _now;
    // عشان followTravel ما يقراش الموقع تاني في نفس الإقلاع.
    _lastTravelAttempt = now;

    final fix = await _gateway.fix();
    if (fix == null) {
      // مفيش صلاحية أو القراءة فشلت: بنفضل على آخر مكان معروف مع تنبيه.
      placeStale.value = true;
      return false;
    }
    if (fix.accuracyM > maxUsefulAccuracyMeters) return false;

    final name = await _gateway.nameFor(fix.lat, fix.lng);
    _settingsBox.put('lastLat', fix.lat);
    _settingsBox.put('lastLng', fix.lng);
    _settingsBox.put('lastFixedAt', now.toIso8601String());
    if (name != null && name.label.isNotEmpty) {
      _settingsBox.put('lastCity', name.label);
      currentCity.value = name.label;
    }
    if (name != null && name.country.isNotEmpty) {
      _settingsBox.put('lastCountry', name.country);
    }
    placeStale.value = false;

    await _calculatePrayerTimes(fix.lat, fix.lng, reschedule: false);
    _updateNextPrayer();
    await _ensureTodaySchedule();
    return true;
  }

  /// جدول إشعارات النهاردة: بيتأكد بعد أول frame وبس لو ناقص فعلاً — مش كل
  /// إقلاع، عشان الإقلاع ما يستناش عشرات رحلات platform channel.
  Future<void> _ensureTodaySchedule() async {
    if (!Get.isRegistered<NotificationService>()) return;
    try {
      final service = Get.find<NotificationService>();
      if (await service.hasScheduleForToday()) return;
      await _rescheduleAllNotifications();
    } catch (e) {
      debugPrint('Today schedule check failed: $e');
    }
  }

  /// «تحديث الموقع» من الواجهة: بيتخطى الـthrottle.
  Future<bool> refreshLocationNow() => followTravel(force: true);

  /// تتبّع السفر: قراءة موقع واحدة (بحد أدنى ٣٠ دقيقة بين المحاولات)، ولو
  /// المكان اتغير بمسافة معتبرة أو البلد اتغير بنحدّث المواقيت والاسم
  /// والإشعارات. مفيش تتبع مستمر ومفيش صلاحية في الخلفية.
  Future<bool> followTravel({bool force = false}) async {
    // الموقع اليدوي بيتحترم: مفيش أي قراءة ومفيش طلب صلاحية.
    if (_settingsBox.get('useManualLocation', defaultValue: false) == true) {
      return false;
    }
    final now = _now;
    if (!force &&
        _lastTravelAttempt != null &&
        now.difference(_lastTravelAttempt!) < travelThrottle) {
      return false;
    }
    _lastTravelAttempt = now;

    final fix = await _gateway.fix();
    if (fix == null) {
      // مفيش صلاحية أو القراءة فشلت: بنفضل على آخر مكان معروف مع تنبيه.
      placeStale.value = true;
      return false;
    }
    // قراءة مش دقيقة كفاية: ما نغيّرش حاجة عشان ما نحركش المواقيت بالغلط.
    if (fix.accuracyM > maxUsefulAccuracyMeters) return false;

    final savedLat = _settingsBox.get('lastLat');
    final savedLng = _settingsBox.get('lastLng');
    final savedCountry = (_settingsBox.get('lastCountry') ?? '').toString();

    final name = await _gateway.nameFor(fix.lat, fix.lng);
    final country = (name?.country.isNotEmpty ?? false)
        ? name!.country
        : savedCountry;

    final moved = (savedLat is! num || savedLng is! num)
        ? true
        : _gateway.distanceMeters(savedLat.toDouble(), savedLng.toDouble(),
                fix.lat, fix.lng) >=
            travelDistanceMeters;
    final countryChanged = country.isNotEmpty &&
        savedCountry.isNotEmpty &&
        country != savedCountry;

    if (!moved && !countryChanged) {
      placeStale.value = false;
      return false;
    }

    _settingsBox.put('lastLat', fix.lat);
    _settingsBox.put('lastLng', fix.lng);
    _settingsBox.put('lastFixedAt', now.toIso8601String());
    if (country.isNotEmpty) _settingsBox.put('lastCountry', country);
    // الـgeocode لو فشل ما نمسحش الاسم القديم.
    if (name != null && name.label.isNotEmpty) {
      _settingsBox.put('lastCity', name.label);
      currentCity.value = name.label;
    }
    placeStale.value = false;

    await _calculatePrayerTimes(fix.lat, fix.lng);
    // تغيير البلد معناه تغيير توقيت: لازم نحدّث المنطقة الزمنية ونعيد
    // جدولة الإشعارات، وإلا الأذان هيفضل على توقيت البلد القديم.
    if (countryChanged) {
      await _applyTimeZone();
    }
    _updateNextPrayer();
    return true;
  }

  Future<void> _applyTimeZone() async {
    if (!Get.isRegistered<NotificationService>()) return;
    try {
      await Get.find<NotificationService>().applyTimeZone();
    } catch (e) {
      debugPrint('Time zone update failed: $e');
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

  Future<void> _calculatePrayerTimes(double lat, double lng,
      {bool reschedule = true}) async {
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

    // إعادة الجدولة بتتنادى بس لما تكون مطلوبة (تغيير إعدادات/سفر)، مش على
    // مسار أول frame.
    if (reschedule) {
      await _rescheduleAllNotifications();
    }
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
