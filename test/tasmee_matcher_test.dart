import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_matcher.dart';

void main() {
  List<String> n(String s) => normalizeArabic(s).split(' ');

  final nisa = n('يَـٰٓأَيُّهَا ٱلنَّاسُ ٱتَّقُواْ رَبَّكُمُ ٱلَّذِي خَلَقَكُم');

  test('normalize strips marks and unifies letters', () {
    expect(normalizeArabic('ٱلرَّحۡمَٰنِ'), 'الرحمن');
    expect(normalizeArabic('وَٱلۡأَرۡحَامَۚ'), 'والارحام');
  });

  test('all correct', () {
    final r = evaluateRecitation(nisa, n('يا ايها الناس اتقوا ربكم الذي خلقكم'), []);
    expect(r.done, nisa.length);
    expect(r.errorPos, isNull);
  });

  test('split word from speech engine is accepted', () {
    final r = evaluateRecitation(nisa, ['يا', 'ايها', 'الناس'], []);
    expect(r.done, 2);
    expect(r.errorPos, isNull);
  });

  test('wrong word is flagged at its position', () {
    final r = evaluateRecitation(nisa, n('يا ايها الناس اتقوا الله'), []);
    expect(r.done, 3);
    expect(r.errorPos, 3);
  });

  test('tentative wrong word is not a mistake yet', () {
    final r = evaluateRecitation(nisa, n('يا ايها الناس اتقوا'), ['الله']);
    expect(r.errorPos, isNull);
    expect(r.done, 3);
  });
}
