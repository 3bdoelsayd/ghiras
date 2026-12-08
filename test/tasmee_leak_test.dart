import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_align.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_judge.dart';

/// الصفحة ما تتكتبش كلها على القارئ مهما كان الصوت مش واضح: المؤشر ما بيعديش
/// آخر كلمة عليها دليل إنه قالها، والكشف ما بيعديش المؤشر.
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

void main() {
  test('صوت مش واضح في آية 10 ما بيكتبش الصفحة ولا بيعلّم في آية 11', () {
    final page = [for (var a = 6; a <= 16; a++) unitsOf(2, a)];
    final perAyah = [for (final a in page) wordsOf(a)];
    final starts = <int>[];
    var acc = 0;
    for (final w in perAyah) {
      starts.add(acc);
      acc += w.length;
    }
    final a10 = [
      for (final w in perAyah[4])
        for (final id in w) HeardUnit(id, 1.0),
    ];
    final a10End = starts[5] - 1;
    final rng = Random(7);
    var cursor = starts[4];
    for (var t = 0; t < 40; t++) {
      // وحدات غلط بتتزقّ بين الكلام ووحدات بتضيع، زي ما المحرك بيرجّع.
      final heard = <HeardUnit>[];
      final noiseP = rng.nextDouble() * 0.35;
      final dropP = rng.nextDouble() * 0.3;
      for (final u in a10) {
        if (rng.nextDouble() < dropP) continue;
        if (rng.nextDouble() < noiseP) {
          heard.add(HeardUnit(2 + rng.nextInt(33), 0.2 + rng.nextDouble() * 0.4));
        }
        heard.add(HeardUnit(u.id, 0.5 + rng.nextDouble() * 0.5));
      }
      final judge = TasmeeJudge.fromAyahs(page);
      cursor = starts[4];
      for (var at = 12; at < heard.length + 12; at += 12) {
        final end = at > heard.length ? heard.length : at;
        final r = judge.judgeHeard(heard.sublist(0, end), anchorWord: cursor);
        final next = cursorLimit(
            cursorValue: cursor, cursorWord: r.cursorWord, aligned: r.words);
        final reach =
            furthestReached(result: r, cursorValue: next, currentFurthest: 0);
        expect(next, lessThanOrEqualTo(a10End),
            reason: 'trial $t chunk $end: cursor $next past ayah 10 ($a10End)');
        expect(reach, lessThanOrEqualTo(next),
            reason: 'trial $t chunk $end: reveal $reach past cursor $next');
        // المطابقة نفسها ممكن تعلّم على كلمة قدامه (ضوضاء)، بس التطبيق ما
        // بيشتغلش على غير اللي عند المؤشر أو وراه.
        final acted = r.flagged.where((w) => w.word < next);
        expect(acted.length, lessThanOrEqualTo(1),
            reason: 'trial $t chunk $end: acted on ${acted.length} mistakes');
        cursor = next;
      }
    }
  });
}
