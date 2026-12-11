import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_align.dart';

/// شكوى ١١ ديسمبر: المايك شغال والقارئ ساكت أو بيتكلم في الواتساب، والتطبيق
/// بيمشي في النص لوحده. والطرف التاني لنفس المشكلة: الشرط ما يبقاش صارم
/// لدرجة إن القراية الصح تتجمّد على أول كلمة.
///
/// القاعدة: الدليل هو وحدات طابقت النص بالظبط، مش ثقة الموديل — ثقة الموديل
/// على أجهزة المستخدم بتنزل مع إن القراية صح.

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
  final bayyina = [unitsOf(98, 1), unitsOf(98, 2), unitsOf(98, 3)];
  final passage = ExpectedPassage.fromAyahs(bayyina);

  test('ضوضاء: وحدات عشوائية ما بتقدّمش المؤشر', () {
    final rnd = Random(7);
    final noise = [
      for (var i = 0; i < 90; i++) HeardUnit(2 + rnd.nextInt(40), 0.25),
    ];
    final r = aligner.align(passage, noise);
    expect(isRecitationChunk(
      heardUnits: r.heardUnits,
      exactUnits: r.exactUnits,
    ), isFalse);
    expect(cursorLimit(
      cursorValue: 0,
      cursorWord: r.cursorWord,
      aligned: r.words,
    ), 0, reason: 'المؤشر مايتحركش ولا كلمة');
  });

  test('كلام واثق بعيد عن النص ما بيعملش تقدم', () {
    final speech = [
      for (var i = 0; i < 60; i++) HeardUnit(2 + (i * 7) % 45, 0.95),
    ];
    final r = aligner.align(passage, speech);
    expect(isRecitationChunk(
      heardUnits: r.heardUnits,
      exactUnits: r.exactUnits,
    ), isFalse);
    expect(cursorLimit(
      cursorValue: 0,
      cursorWord: r.cursorWord,
      aligned: r.words,
    ), 0);
  });

  test('قراية صح بثقة واطية (زي أجهزة المستخدم) لسه بتتقدم', () {
    final heard = hear([for (final a in bayyina) ...wordsOf(a)],
        confidence: 0.45);
    final r = aligner.align(passage, heard);
    expect(r.exactUnits, greaterThan(0));
    expect(isRecitationChunk(
      heardUnits: r.heardUnits,
      exactUnits: r.exactUnits,
    ), isTrue, reason: 'القراية الصح ما تتجمّدش بسبب الثقة');
    expect(r.cursorWord, greaterThan(0));
  });

  test('قراية صح بثقة عالية بتتقدم', () {
    final heard = hear([for (final a in bayyina) ...wordsOf(a)]);
    final r = aligner.align(passage, heard);
    expect(isRecitationChunk(
      heardUnits: r.heardUnits,
      exactUnits: r.exactUnits,
    ), isTrue);
    expect(cursorLimit(
      cursorValue: 0,
      cursorWord: r.cursorWord,
      aligned: r.words,
    ), greaterThan(0));
  });

  test('جزء فاضي أو وحدات قليلة ما بتحركش حاجة', () {
    expect(isRecitationChunk(heardUnits: 0, exactUnits: 0), isFalse);
    expect(isRecitationChunk(heardUnits: 6, exactUnits: 0), isFalse);
  });
}
