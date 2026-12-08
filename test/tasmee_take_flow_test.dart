import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:quranlab_tajweedformer/quranlab_tajweedformer.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_align.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_judge.dart';

/// صفحة ٣ من المصحف: البقرة ٦..١٦. القراية المتواصلة عليها كانت بتوقف المطابقة
/// بعد شوية آيات والشاشة تقف مكانها والقارئ بيكمّل.
List<int> unitsOf(int surah, int ayah) {
  final file = File('assets/tasmee/units/$surah.json');
  final table = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  return List<int>.from(table['$ayah'] as List);
}

final pageAyat = [for (var ayah = 6; ayah <= 16; ayah++) unitsOf(2, ayah)];

TajweedToken token(int id, int ms) => TajweedToken(
    id: id, name: 't$id', firstMs: ms, peakMs: ms, lastMs: ms, confidence: 1.0);

/// نفس اللي المحرك بيبعته: الوحدات المسموعة من أول الجلسة لحد الجزء ده.
TajweedDecoded heardSoFar(List<int> ids, int upto) => TajweedDecoded(
      tokens: [
        for (var i = 0; i < upto && i < ids.length; i++) token(ids[i], i * 130),
      ],
      frames: const [],
      settled: 0,
      isFinal: false,
      wordBar: 1,
    );

void main() {
  final judge0 = TasmeeJudge.fromAyahs(pageAyat);
  final words = judge0.passage.wordCount;

  test('القراية المتواصلة على الصفحة ما بتوقفش المؤشر', () {
    final judge = TasmeeJudge.fromAyahs(pageAyat);
    final flat = <int>[];
    for (final ayah in pageAyat) {
      flat.addAll(ayah);
    }
    // ٥٪ من الوحدات بتتسمع غلط، زي ما بيحصل على جهاز حقيقي.
    final rnd = math.Random(3);
    final noisy = <int>[
      for (final id in flat)
        rnd.nextDouble() < 0.05 ? 2 + rnd.nextInt(27) : id,
    ];

    var cursor = 0;
    var stuck = 0;
    var worstStuck = 0;
    var sawMatch = false;
    for (var upto = 8; upto <= noisy.length; upto += 8) {
      final before = cursor;
      final result = judge.judge(heardSoFar(noisy, upto), anchorWord: cursor);
      final advance = result.cursorWord - cursor;
      if (advance <= 3 || result.matchedUnits >= advance * 3) {
        if (result.cursorWord > cursor) cursor = result.cursorWord;
      }
      if (result.matchedUnits > 0) sawMatch = true;
      if (!sawMatch) continue; // أول أجزاء قبل أي مطابقة مش «وقفة».
      stuck = cursor > before ? 0 : stuck + 1;
      if (stuck > worstStuck) worstStuck = stuck;
    }

    expect(cursor, greaterThanOrEqualTo(words - 8),
        reason: 'المؤشر لازم يوصل لآخر الصفحة مع القراية المتواصلة');
    expect(worstStuck, lessThan(12),
        reason: 'ما يقفش مكانه أكتر من شوية أجزاء ورا بعض');
  });

  test('وحدة ناقصة في نص الصفحة ما بتجمّدش المؤشر', () {
    final judge = TasmeeJudge.fromAyahs(pageAyat);
    final flat = <int>[];
    for (final ayah in pageAyat) {
      flat.addAll(ayah);
    }
    // بنشيل وحدة من كلمة في نص الصفحة: الكلمة نفسها ناقصة، والباقي مقروء صح.
    final hole = flat.length ~/ 2;
    final withHole = <int>[
      for (var i = 0; i < flat.length; i++)
        if (i != hole) flat[i],
    ];
    final result = judge.judgeUnits([
      for (var i = 0; i < withHole.length; i++)
        HeardUnit(withHole[i], 1.0),
    ]);
    expect(result.cursorWord, greaterThanOrEqualTo(words - 3),
        reason: 'وحدة ناقصة في النص ما تمنعش المطابقة من إنها تكمل');
  });

  test('الرجوع لآية سابقة بيلحقه وبيكمّل لقدام تاني', () {
    final judge = TasmeeJudge.fromAyahs(pageAyat);
    final flat = <int>[];
    for (final ayah in pageAyat) {
      flat.addAll(ayah);
    }
    final p = judge.passage;
    var ms = 0;
    TajweedDecoded chunk(List<int> ids) => TajweedDecoded(
          tokens: [
            for (final id in ids)
              TajweedToken(
                  id: id,
                  name: 't',
                  firstMs: ms += 130,
                  peakMs: ms,
                  lastMs: ms,
                  confidence: 1.0),
          ],
          frames: const [],
          settled: 0,
          isFinal: false,
          wordBar: 1,
        );

    // الأول: قرأ من أول الصفحة لحد آخر الآية التانية (كلمة ٢٢).
    final upTo = 23;
    final firstRun = flat.sublist(0, p.firstUnitOf(upTo));
    var cursor = 0;
    for (var end = 8; end <= firstRun.length; end += 8) {
      final r = judge.judge(chunk(firstRun.sublist(0, end)), anchorWord: cursor);
      if (r.cursorWord > cursor) cursor = r.cursorWord;
    }
    expect(cursor, greaterThanOrEqualTo(upTo - 6),
        reason: 'لازم يكون وصل لآخر اللي قراه');

    // وقفة، وبعدها جلسة جديدة وهو بيرجع يعيد الآية من كلمة ١١.
    judge.reset();
    final reread = flat.sublist(p.firstUnitOf(11), p.firstUnitOf(upTo));
    var lowest = cursor;
    for (var end = 8; end <= reread.length; end += 8) {
      final r = judge.judge(chunk(reread.sublist(0, end)), anchorWord: cursor);
      if (r.cursorWord >= 0 && r.cursorWord < cursor) {
        cursor = r.cursorWord;
        if (cursor < lowest) lowest = cursor;
      } else if (r.cursorWord > cursor) {
        cursor = r.cursorWord;
      }
    }
    expect(lowest, lessThanOrEqualTo(12),
        reason: 'لازم يلحق القارئ وهو راجع يعيد الآية');

    // وبعدين بيكمّل لقدام من مكانه.
    final after = <int>[...reread, ...flat.sublist(p.firstUnitOf(upTo))];
    for (var end = reread.length + 8; end <= after.length; end += 8) {
      final r = judge.judge(chunk(after.sublist(0, end)), anchorWord: cursor);
      if (r.cursorWord > cursor) cursor = r.cursorWord;
    }
    expect(cursor, greaterThanOrEqualTo(words - 10),
        reason: 'بعد ما رجع، لازم يكمّل لقدام لحد آخر الصفحة');
  });
}
