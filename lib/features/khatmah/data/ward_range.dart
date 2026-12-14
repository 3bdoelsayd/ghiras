import 'package:quran/quran.dart' as quran;

/// ورد الختمة معروض بالقرآن مش بأرقام صفحات لوحدها: من سورة كذا آية كذا
/// (صفحة كذا) إلى سورة كذا آية كذا (صفحة كذا).
class WardRange {
  final int startPage;
  final int endPage;
  final String startSurah;
  final int startAyah;
  final String endSurah;
  final int endAyah;

  const WardRange({
    required this.startPage,
    required this.endPage,
    required this.startSurah,
    required this.startAyah,
    required this.endSurah,
    required this.endAyah,
  });

  /// المصحف ٦٠٤ صفحات، وأي رقم بره المدى بيتقص.
  static int _safePage(int page) => page.clamp(1, 604);

  /// كل صفحة عندها سورة ومدى آيات: {surah, start, end}.
  static ({String surah, int ayah}) _firstAyah(int page) {
    final first = quran.getPageData(_safePage(page)).first;
    return (
      surah: quran.getSurahNameArabic(first['surah'] as int),
      ayah: first['start'] as int,
    );
  }

  static ({String surah, int ayah}) _lastAyah(int page) {
    final last = quran.getPageData(_safePage(page)).last;
    return (
      surah: quran.getSurahNameArabic(last['surah'] as int),
      ayah: last['end'] as int,
    );
  }

  factory WardRange.of(int startPage, int endPage) {
    final int start = _safePage(startPage);
    final int end = _safePage(endPage < start ? start : endPage);
    final from = _firstAyah(start);
    final to = _lastAyah(end);
    return WardRange(
      startPage: start,
      endPage: end,
      startSurah: from.surah,
      startAyah: from.ayah,
      endSurah: to.surah,
      endAyah: to.ayah,
    );
  }

  bool get isSinglePage => startPage == endPage;

  String get startSurahLine => 'سورة $startSurah';
  String get endSurahLine => 'سورة $endSurah';

  String get startAyahLabel => 'آية $startAyah';
  String get endAyahLabel => 'آية $endAyah';

  String get startPageLabel => 'صفحة $startPage';
  String get endPageLabel => 'صفحة $endPage';

  /// سطر واحد مختصر: «من سورة الفاتحة آية ١ (صفحة ١) إلى سورة البقرة آية ٢١ (صفحة ٢١)»
  String get summary => isSinglePage
      ? 'سورة $startSurah · آية $startAyah (صفحة $startPage)'
      : 'من سورة $startSurah آية $startAyah (صفحة $startPage) '
          'إلى سورة $endSurah آية $endAyah (صفحة $endPage)';
}
