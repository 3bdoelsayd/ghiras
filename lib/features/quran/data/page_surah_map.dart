import 'package:quran/quran.dart' as quran;

class PageSurahMap {
  // تخزين البيانات بعد أول عملية حساب لكي لا تتكرر أبداً
  static Map<int, Map<String, dynamic>>? _cachedMap;

  static Map<int, Map<String, dynamic>> getFullMap() {
    if (_cachedMap != null) return _cachedMap!;
    _cachedMap = {};
    return _cachedMap!;
  }

  static Map<String, dynamic> getPageInfo(int page) {
    _cachedMap ??= {};
    // المصحف ٦٠٤ صفحات: أي رقم بره المدى بيتقص على ٦٠٤ بدل ما مكتبة الصفحات
    // ترمي «Invalid page number ... got 605» وتوقع الشاشة.
    final int safePage = page.clamp(1, 604);
    if (_cachedMap!.containsKey(safePage)) return _cachedMap![safePage]!;

    int surah = quran.getPageData(safePage)[0]['surah'];
    int juz = ((safePage - 2) / 20).floor() + 1;
    if (safePage <= 21) juz = 1;
    if (juz > 30) juz = 30;
    if (juz < 1) juz = 1;

    final info = {
      'surah': quran.getSurahNameArabic(surah),
      'juz': juz,
      'surahNumber': surah,
    };
    _cachedMap![safePage] = info;
    return info;
  }
}
