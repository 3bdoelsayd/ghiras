import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/tasmee/quran_lab_service.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_align.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_judge.dart';

/// محاكاة لدورة الشوط في `_runTakes`: المحرك بيبعت أجزاء ورا بعض، وكل جزء
/// بيتحكم لوحده بمرساة على المؤشر اللي على الشاشة، وبعدين `cursorLimit`
/// وبوابة `exactUnits` بيقرروا يحركوا المؤشر ولا لأ.
///
/// الغرض: نتأكد إن قراءة صحيحة بتوصل لآخر الصفحة، وإن كلمة واحدة غلط أو
/// ما اتسمعتش ما بتجمّدش المؤشر لباقي الصفحة.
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

/// بيقرا [words] جزء ورا جزء (٣ كلمات كل جزء) زي ما المحرك بيبعت، ويرجّع
/// آخر مؤشر وصلت له الشاشة.
int recite(
  TasmeeJudge judge,
  List<List<int>> words, {
  Set<int> wrongWords = const {},
}) {
  var cursor = 0;
  const chunkWords = 3;
  for (var wi = 0; wi < words.length; wi += chunkWords) {
    final endWord = (wi + chunkWords).clamp(0, words.length);
    final heard = <HeardUnit>[];
    for (var w = wi; w < endWord; w++) {
      if (wrongWords.contains(w)) {
        // كلمة اتقالت غلط: وحدات مش موجودة في المتوقع.
        heard.add(const HeardUnit(37, 1.0));
        continue;
      }
      for (final id in words[w]) {
        heard.add(HeardUnit(id, 1.0));
      }
    }
    final result = judge.judgeHeard(heard, anchorWord: cursor);
    final target = cursorLimit(
      cursorValue: cursor,
      cursorWord: result.cursorWord,
      aligned: result.words,
    );
    if (target > cursor) {
      final advance = target - cursor;
      if (result.exactUnits >= advance * 2) cursor = target;
    }
  }
  return cursor;
}

void main() {
  setUpAll(() => QuranLabService.keyOverride = 'test-key');

  // البقرة ١-٧: نفس بداية صفحة ٢/٣ اللي بيقراها.
  final ayat = [for (var a = 1; a <= 7; a++) unitsOf(2, a)];
  final words = [for (final ayah in ayat) ...wordsOf(ayah)];

  test('قراءة صحيحة بتوصل لآخر كلمة في الصفحة', () {
    final judge = TasmeeJudge.fromAyahs(ayat);
    final cursor = recite(judge, words);
    expect(cursor, judge.passage.wordCount - 1);
  });

  test('البسملة قبل الآيات ما بتكسرش المطابقة', () {
    // القارئ بيبدأ بالبسملة، والبسملة مش جزء من نص الصفحة في المتوقع.
    final judge = TasmeeJudge.fromAyahs(ayat);
    final basmala = [
      for (final id in unitsOf(1, 1)) HeardUnit(id, 1.0),
    ];
    var cursor = 0;
    var stuck = 0;
    const chunkWords = 3;
    for (var wi = 0; wi < words.length; wi += chunkWords) {
      final endWord = (wi + chunkWords).clamp(0, words.length);
      final heard = <HeardUnit>[
        if (wi == 0) ...basmala,
        for (var w = wi; w < endWord; w++)
          for (final id in words[w]) HeardUnit(id, 1.0),
      ];
      final result = judge.judgeHeard(heard, anchorWord: cursor);
      final target = cursorLimit(
        cursorValue: cursor,
        cursorWord: result.cursorWord,
        aligned: result.words,
        stuckChunks: stuck,
      );
      if (target > cursor) {
        final advance = target - cursor;
        if (result.exactUnits >= advance * 2) {
          cursor = target;
          stuck = 0;
        } else {
          stuck++;
        }
      } else {
        stuck++;
      }
    }
    expect(cursor, judge.passage.wordCount - 1);
  });

  test('كلمة غلط في النص ما بتجمّدش المؤشر', () {
    final judge = TasmeeJudge.fromAyahs(ayat);
    final cursor = recite(judge, words, wrongWords: {12, 13});
    // المؤشر لازم يعدي الغلط ويكمّل لآخر الصفحة.
    expect(cursor, judge.passage.wordCount - 1);
  });
}
