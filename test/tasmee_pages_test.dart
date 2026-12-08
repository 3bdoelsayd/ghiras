import 'package:flutter_test/flutter_test.dart';
import 'package:quran/quran.dart' as quran;
import 'package:ghiras/features/quran/logic/tasmee_dependencies.dart';

/// القلب بين الصفحات جوه التسميع: كل المصحف في وضع الصفحة، وصفحات السورة بس في
/// وضع «تسميع سورة».
void main() {
  test('وضع الصفحة بيتنقّل في المصحف كله', () {
    final pages = tasmeePages(pageNumber: 2);
    expect(pages.length, 604);
    expect(pages.first, 1);
    expect(pages.last, 604);
    expect(tasmeePageIndex(pages, 2), 1);
    expect(tasmeePageIndex(pages, 601), 600);
    // الصفحة اللي بعد 2 هي 3، واللي قبلها 1.
    expect(pages[tasmeePageIndex(pages, 2) + 1], 3);
    expect(pages[tasmeePageIndex(pages, 2) - 1], 1);
  });

  test('وضع السورة بيتنقّل في صفحات السورة بس', () {
    final pages = tasmeePages(surah: 2, pageNumber: 2);
    expect(pages, quran.getSurahPages(2));
    expect(pages.first, 2);
    expect(pages.contains(1), isFalse);
    expect(tasmeePageIndex(pages, 3), 1);
    // آخر صفحة في السورة، القلب بعدها بيقف.
    expect(tasmeePageIndex(pages, pages.last), pages.length - 1);
  });

  test('صفحة مش موجودة في القايمة بتبدأ من الأول', () {
    final pages = tasmeePages(surah: 1, pageNumber: 601);
    expect(tasmeePageIndex(pages, 601), 0);
  });

  test('صفحة فيها أكتر من سورة: كل سورة ليها نطاق لوحدها', () {
    final data = quran.getPageData(604);
    expect(data.length, greaterThan(1));
    final surahs = [for (final e in data) e['surah'] as int];
    expect(surahs, contains(112));
    // اختيار سورة واحدة على صفحة فيها كذا سورة بيفضل على نفس الصفحة.
    for (final s in surahs) {
      final pages = tasmeePages(surah: s, pageNumber: 604);
      expect(pages.contains(604), isTrue, reason: 'سورة $s');
      expect(tasmeePageIndex(pages, 604), greaterThanOrEqualTo(0));
    }
  });
}
