import 'package:home_widget/home_widget.dart';
import 'package:quran/quran.dart' as quran;
import 'dart:math';

/// خدمة إدارة الـ Widgets على الشاشة الرئيسية
class HomeWidgetService {
  static const String _verseOfDayKey = 'verse_of_day';
  static const String _verseTranslationKey = 'verse_translation';
  static const String _surahNameKey = 'surah_name';
  static const String _ayahNumberKey = 'ayah_number';

  /// تحديث widget آية اليوم
  static Future<void> updateVerseOfDay() async {
    try {
      // اختيار آية عشوائية
      final random = Random();
      final surahNumber = random.nextInt(114) + 1; // 1-114
      final totalAyahs = quran.getVerseCount(surahNumber);
      final ayahNumber = random.nextInt(totalAyahs) + 1;

      // جلب بيانات الآية
      final verse = quran.getVerse(surahNumber, ayahNumber);
      final surahName = quran.getSurahNameArabic(surahNumber);

      // حفظ البيانات في SharedPreferences للـ widget
      await HomeWidget.saveWidgetData<String>(_verseOfDayKey, verse);
      await HomeWidget.saveWidgetData<String>(_surahNameKey, surahName);
      await HomeWidget.saveWidgetData<int>(_ayahNumberKey, ayahNumber);

      // تحديث الـ widget
      await HomeWidget.updateWidget(
        name: 'VerseOfDayWidget',
        androidName: 'VerseOfDayWidgetProvider',
        iOSName: 'VerseOfDayWidget',
      );
    } catch (e) {
      print('Error updating verse of day widget: $e');
    }
  }

  /// تحديث widget مواقيت الصلاة
  static Future<void> updatePrayerTimesWidget({
    required String nextPrayer,
    required String nextPrayerTime,
    required Map<String, String> allPrayers,
  }) async {
    try {
      await HomeWidget.saveWidgetData<String>('next_prayer', nextPrayer);
      await HomeWidget.saveWidgetData<String>('next_prayer_time', nextPrayerTime);

      // حفظ كل مواقيت الصلاة
      await HomeWidget.saveWidgetData<String>('fajr_time', allPrayers['fajr'] ?? '');
      await HomeWidget.saveWidgetData<String>('dhuhr_time', allPrayers['dhuhr'] ?? '');
      await HomeWidget.saveWidgetData<String>('asr_time', allPrayers['asr'] ?? '');
      await HomeWidget.saveWidgetData<String>('maghrib_time', allPrayers['maghrib'] ?? '');
      await HomeWidget.saveWidgetData<String>('isha_time', allPrayers['isha'] ?? '');

      await HomeWidget.updateWidget(
        name: 'PrayerTimesWidget',
        androidName: 'PrayerTimesWidgetProvider',
        iOSName: 'PrayerTimesWidget',
      );
    } catch (e) {
      print('Error updating prayer times widget: $e');
    }
  }

  /// تحديث widget العداد التنازلي للصلاة
  static Future<void> updatePrayerCountdownWidget({
    required String nextPrayer,
    required String countdown,
  }) async {
    try {
      await HomeWidget.saveWidgetData<String>('next_prayer', nextPrayer);
      await HomeWidget.saveWidgetData<String>('countdown', countdown);

      await HomeWidget.updateWidget(
        name: 'PrayerCountdownWidget',
        androidName: 'PrayerCountdownWidgetProvider',
        iOSName: 'PrayerCountdownWidget',
      );
    } catch (e) {
      print('Error updating prayer countdown widget: $e');
    }
  }

  /// تحديث widget الأذكار
  static Future<void> updateAthkarWidget({
    required String thikrText,
    required String thikrCategory,
  }) async {
    try {
      await HomeWidget.saveWidgetData<String>('thikr_text', thikrText);
      await HomeWidget.saveWidgetData<String>('thikr_category', thikrCategory);

      await HomeWidget.updateWidget(
        name: 'AthkarWidget',
        androidName: 'AthkarWidgetProvider',
        iOSName: 'AthkarWidget',
      );
    } catch (e) {
      print('Error updating athkar widget: $e');
    }
  }

  /// تهيئة الـ Widgets عند بدء التطبيق
  static Future<void> initializeWidgets() async {
    try {
      // تحديث آية اليوم
      await updateVerseOfDay();

      // يمكن إضافة تحديثات أخرى هنا
    } catch (e) {
      print('Error initializing widgets: $e');
    }
  }

  /// معالجة النقر على الـ widget (deep link)
  static Future<void> setAppGroupId(String groupId) async {
    await HomeWidget.setAppGroupId(groupId);
  }

  /// الاستماع لأحداث النقر على الـ widget
  static Stream<Uri?> get widgetClicked => HomeWidget.widgetClicked;
}
