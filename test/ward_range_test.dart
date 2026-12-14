import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/khatmah/data/ward_range.dart';

/// الورد معروض بالقرآن: من سورة كذا آية كذا (صفحة كذا) إلى سورة كذا آية كذا.
void main() {
  test('الورد الأول في الختمة: الفاتحة ١ → البقرة ١٤١', () {
    final w = WardRange.of(1, 21);
    expect(w.startPage, 1);
    expect(w.endPage, 21);
    expect(w.startSurahLine, 'سورة الفاتحة');
    expect(w.startAyahLabel, 'آية 1');
    expect(w.endSurahLine, 'سورة البقرة');
    expect(w.endAyahLabel, 'آية 141');
    expect(w.summary, contains('صفحة 1'));
    expect(w.summary, contains('صفحة 21'));
  });

  test('الورد اللي بعده: البقرة من آية ١٤٢', () {
    final w = WardRange.of(22, 42);
    expect(w.startSurahLine, 'سورة البقرة');
    expect(w.startAyahLabel, 'آية 142');
    expect(w.endPage, 42);
  });

  test('ورد بيعدي أكتر من سورة', () {
    final w = WardRange.of(62, 81);
    expect(w.startSurahLine, 'سورة آل عمران');
    expect(w.endSurahLine, 'سورة النساء');
  });

  test('صفحة واحدة: البداية والنهاية نفس الصفحة', () {
    final w = WardRange.of(5, 5);
    expect(w.isSinglePage, isTrue);
    expect(w.startPage, 5);
    expect(w.endPage, 5);
    expect(w.summary, contains('صفحة 5'));
  });

  test('أرقام بره المصحف بتتقص على ٦٠٤', () {
    final w = WardRange.of(600, 900);
    expect(w.endPage, 604);
    expect(w.startPage, 600);
  });
}
