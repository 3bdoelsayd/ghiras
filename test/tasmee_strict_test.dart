import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_align.dart';

/// شكوى ١١ ديسمبر: المايك شغال والقارئ ساكت أو بيتكلم في الواتساب، والتطبيق
/// بيمشي في النص لوحده. الاختبار ده بيثبّت القاعدة: صوت مش قريب من النص
/// ما يحرّكش المؤشر ولا كلمة.

List<int> unitsOf(int surah, int ayah) {
  final file = File('assets/tasmee/units/$surah.json');
  final table = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  return List<int>.from(table['$ayah'] as List);
}

List<List<int>> wordsOf(List<int> ids) {
  final words = <List<int>>[];
  var current = <int>[];
  for (final id in ids) {
    if (id == 1) {
      if (current.isNotEmpty) words.add(current);
      current = <int>[];
      continue;
    }
    current.add(id);
  }
  if (current.isNotEmpty) words.add(current);
  return words;
}

List<HeardUnit> hear(List<List<int>> words, {double confidence = 1.0}) => [
      for (final word in words)
        for (final id in word) HeardUnit(id, confidence),
    ];

void main() {
  const aligner = TasmeeAligner();
  // سورة البينة — نفس الصفحة اللي في فيديو المستخدم.
  final bayyina = [unitsOf(98, 1), unitsOf(98, 2), unitsOf(98, 3)];
  final passage = ExpectedPassage.fromAyahs(bayyina);

  test('noise at low confidence is not evidence', () {
    final rnd = Random(7);
    // وحدات عشوائية زي اللي المحرك بيرجّعها على كلام عادي: مش من النص
    // وثقتها واطية.
    final noise = [
      for (var i = 0; i < 90; i++) HeardUnit(2 + rnd.nextInt(40), 0.25),
    ];
    final r = aligner.align(passage, noise);
    expect(r.strongMatchedUnits, 0, reason: 'ولا وحدة تتحسب دليل');
    expect(r.exactUnits, 0);
    expect(r.cursorWord, -1, reason: 'المؤشر مايتحركش');
    expect(r.heardStrongUnits, 0);
    expect(isRecitationChunk(
      heardStrongUnits: r.heardStrongUnits,
      matchedUnits: r.strongMatchedUnits,
    ), isFalse);
  });

  test('confident speech far from the text does not advance the cursor', () {
    // كلام عادي الموديل واثق فيه: وحدات مش من الآية بثقة عالية.
    final speech = [
      for (var i = 0; i < 60; i++) HeardUnit(2 + (i * 7) % 45, 0.9),
    ];
    final r = aligner.align(passage, speech);
    expect(isRecitationChunk(
      heardStrongUnits: r.heardStrongUnits,
      matchedUnits: r.matchedUnits,
    ), isFalse,
        reason: 'معظم اللي اتسمع مش من النص، يبقى مش قراية');
    expect(cursorLimit(
      cursorValue: 0,
      cursorWord: r.cursorWord,
      aligned: r.words,
    ), 0);
  });

  test('real recitation still advances', () {
    final heard = hear([for (final a in bayyina) ...wordsOf(a)]);
    final r = aligner.align(passage, heard);
    expect(r.cursorWord, greaterThan(0));
    expect(isRecitationChunk(
      heardStrongUnits: r.heardStrongUnits,
      matchedUnits: r.matchedUnits,
    ), isTrue);
    expect(r.weakMatchedUnits, 0);
  });

  test('a single weak word does not move the cursor on its own', () {
    final words = wordsOf(bayyina[0]);
    final heard = hear(words, confidence: 0.4);
    final r = aligner.align(passage, heard);
    expect(r.strongMatchedUnits, 0);
    expect(r.cursorWord, -1);
  });

  test('confidence floor sits between weak and strong units', () {
    final words = wordsOf(bayyina[0]);
    final weak = aligner.align(passage, hear(words, confidence: 0.59));
    final strong = aligner.align(passage, hear(words, confidence: 0.61));
    expect(weak.cursorWord, -1);
    expect(strong.cursorWord, greaterThanOrEqualTo(0));
  });
}
