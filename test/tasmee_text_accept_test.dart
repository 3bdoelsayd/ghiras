import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_matcher_v2.dart' show normalizeArabic;
import 'package:ghiras/features/quran/tasmee/tasmee_text_track.dart';
import 'package:quran/quran.dart' as quran;

/// اختبار قبول على نصوص المحرك الحقيقية (مسجّلة من الفيديوهين اللي بعتهم
/// المستخدم). النص مش مكتوب بإيدي: ده اللي المحرك كتبه على الصوت.
///
/// (أ) كلام عادي مش قرآن: صفر تقدّم.
/// (ب) قراية الصفحة: المؤشر يمشي على الكلمات اللي اتقالت.
/// (ج) البسملة: مش بتقدّم.
String letters(String s) => normalizeArabic(s).replaceAll(RegExp(r'\s+'), '');

List<String> pageWords(int surah, int fromAyah, int toAyah) {
  final out = <String>[];
  for (var a = fromAyah; a <= toAyah; a++) {
    for (final w in quran.getVerse(surah, a).split(' ')) {
      if (w.trim().isEmpty) continue;
      out.add(letters(w));
    }
  }
  return out;
}

void main() {
  final talk = letters(File('test/fixtures/transcript_talk.txt').readAsStringSync());
  final read = letters(File('test/fixtures/transcript_read.txt').readAsStringSync());

  test('(أ) كلام عادي على صفحة تانية: صفر تقدّم', () {
    // صفحة المستخدم كانت البينة/غيرها؛ نص الكلام العادي ما يلاقيش أي مدى.
    for (final page in [pageWords(98, 1, 8), pageWords(112, 1, 4), pageWords(18, 1, 5)]) {
      final t = trackTranscript(
        pageWords: page,
        transcript: talk,
        nearWord: 0,
        lookAhead: page.length,
      );
      expect(t == null || !t.confident, isTrue, reason: 'page=${page.take(4)} $t');
    }
  });

  test('(ب) قراية حقيقية: المدى بيتلاقى وطويل', () {
    final page = pageWords(67, 1, 5);
    final t = trackTranscript(
      pageWords: page,
      transcript: read,
      nearWord: 0,
      lookAhead: page.length,
    );
    expect(t, isNotNull);
    expect(t!.confident, isTrue, reason: '$t');
    expect(t.matches, greaterThanOrEqualTo(6), reason: '$t');
  });

  test('(ج) البسملة مش بتقدّم', () {
    final page = pageWords(67, 1, 3);
    final t = trackTranscript(
      pageWords: page,
      transcript: letters('بسم الله الرحمن الرحيم'),
      nearWord: 0,
      lookAhead: page.length,
    );
    expect(t == null || !t.confident, isTrue, reason: '$t');
  });
}
