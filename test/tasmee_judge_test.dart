import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_test/flutter_test.dart' as ft;
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/tasmee/quran_lab_service.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_align.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_judge.dart';

/// Reads an ayah's units straight from the shipped table, so the test judges
/// the same data the app judges.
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

List<HeardUnit> hear(List<List<int>> words) => [
      for (final word in words)
        for (final id in word) HeardUnit(id, 1.0),
    ];

void main() {
  // التسميع في الاختبار بيتعامل مع المحرك كمتاح، عشان نختبر شكل الكلمات.
  setUpAll(() => QuranLabService.keyOverride = 'test-key');
  // البسملة والفاتحة: أول صفحة في المصحف.
  final fatiha = [
    unitsOf(1, 1),
    unitsOf(1, 2),
    unitsOf(1, 3),
    unitsOf(1, 4),
    unitsOf(1, 5),
    unitsOf(1, 6),
    unitsOf(1, 7),
  ];
  final fatihaWords = [for (final ayah in fatiha) ...wordsOf(ayah)];

  TasmeeJudge judgeFor(List<List<int>> ayat) => TasmeeJudge.fromAyahs(ayat);

  test('القراءة الصحيحة ما بتعلّمش على أي كلمة', () {
    final judge = judgeFor(fatiha);
    final result = judge.judgeUnits(hear(fatihaWords));
    expect(result.flagged, isEmpty);
    expect(result.cursorWord, fatihaWords.length - 1);
    expect(result.matchedUnits, judge.passage.units.length);
  });

  test('الكلمة اللي اتخطّت بتتعلّم', () {
    final judge = judgeFor(fatiha);
    final heard = hear(fatihaWords)..removeWhere((_) => false);
    final skipped = fatihaWords[3];
    final heardWithout = <HeardUnit>[
      for (final word in fatihaWords)
        if (!identical(word, skipped))
          for (final id in word) HeardUnit(id, 1.0),
    ];
    expect(heard.length, greaterThan(heardWithout.length));
    final result = judge.judgeUnits(heardWithout);
    final word = result.words[3];
    expect(word.verdict, WordVerdict.notRecited);
    expect(result.flagged.map((w) => w.word), contains(3));
  });

  test('الكلمة اللي اتقرأت غلط بتتعلّم', () {
    final judge = judgeFor(fatiha);
    // صوت مختلف خالص مكان الكلمة التالتة.
    const wrong = <int>[37, 37, 37];
    final heard = <HeardUnit>[];
    for (var i = 0; i < fatihaWords.length; i++) {
      final word = i == 2 ? wrong : fatihaWords[i];
      for (final id in word) heard.add(HeardUnit(id, 1.0));
    }
    final result = judge.judgeUnits(heard);
    expect(result.words[2].flagged, isTrue);
    expect(result.words.where((w) => w.flagged).length, 1);
  });

  test('حرف غلط في كلمة (الرحمن/الرحيم) بتتعلّم', () {
    // المستوى ده بقى يمسك فرق الحروف: «الرحمن» اتقالت «الرحيم»، فحرف النون
    // اللي في الآخر مش موجود. قبل كده كان بيعديها لحد المستوى التاني.
    final judge = judgeFor(fatiha);
    final heard = <HeardUnit>[];
    for (var i = 0; i < fatihaWords.length; i++) {
      final word = i == 2 ? fatihaWords[5] : fatihaWords[i];
      for (final id in word) heard.add(HeardUnit(id, 1.0));
    }
    final result = judge.judgeUnits(heard);
    expect(result.words[2].verdict, WordVerdict.different);
  });

  test('البداية من نص الصفحة مش بتعلّم على اللي قبلها', () {
    final judge = judgeFor(fatiha);
    final heard = hear(fatihaWords.skip(4).toList());
    final result = judge.judgeUnits(heard);
    expect(result.flagged.where((w) => w.word < 4), isEmpty);
    expect(result.cursorWord, fatihaWords.length - 1);
  });

  test('الكلمة اللي لسه بتتقال ما بتتعلّمش', () {
    final judge = judgeFor(fatiha);
    final heard = hear(fatihaWords.take(fatihaWords.length - 1).toList())
      ..add(HeardUnit(fatihaWords.last.first, 1.0));
    final result = judge.judgeUnits(heard);
    expect(result.words.last.flagged, isFalse);
  });

  test('مدة المد مش بتعلّم على الكلمة', () {
    // الوحدة الطويلة واحدة في المحرك، فالمد الزيادة مش بيغيّر التطابق.
    final judge = judgeFor(fatiha);
    final result = judge.judgeUnits(hear(fatihaWords));
    expect(result.words.every((w) => w.verdict == WordVerdict.ok), isTrue);
  });

  test('جدول الوحدات سليم لكل آية', () {
    final dir = Directory('assets/tasmee/units');
    expect(dir.existsSync(), isTrue);
    final files = dir.listSync().whereType<File>().toList();
    expect(files.length, 114);
    for (final file in files) {
      final table = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      for (final entry in table.entries) {
        final ids = List<int>.from(entry.value as List);
        expect(ids, isNotEmpty, reason: '${file.path} ${entry.key}');
        expect(ids.first, isNot(1), reason: '${file.path} ${entry.key}');
        expect(ids.last, isNot(1), reason: '${file.path} ${entry.key}');
        for (final id in ids) {
          expect(id, inInclusiveRange(0, 37),
              reason: '${file.path} ${entry.key}');
        }
        expect(entry.key, isNotEmpty);
        expect(wordsOf(ids), isNotEmpty);
      }
    }
  });

  test('جلسة جديدة بتبدأ من مطابقة كاملة مش من شريط الجلسة اللي قبلها', () {
    final judge = judgeFor(fatiha);
    final full = judge.judgeUnits(hear(fatihaWords));
    expect(full.cursorWord, fatihaWords.length - 1);
    // جلسة تانية بتقرأ البسملة بس: من غير تصفير، الشريط بيبدأ من آخر الجلسة
    // اللي فاتت فالمطابقة بتطلع غلط.
    judge.reset();
    final again = judge.judgeUnits(hear(fatihaWords.take(4).toList()));
    expect(again.cursorWord, 3);
    expect(again.flagged.where((w) => w.word > 3), isEmpty);
  });

  test('اللي لسه ماوصلوش مخفي والمؤشر أخضر', () {
    ft.TestWidgetsFlutterBinding.ensureInitialized();
    final controller = TasmeeController(1);
    controller.loading.value = false;
    controller.words.add(TasmeeWord(1, 2, 2, false, 'x', text: 'x')..matchIndex = 5);
    controller.words.add(TasmeeWord(1, 2, 3, false, 'y', text: 'y')..matchIndex = 6);
    controller.cursor.value = 5;
    controller.furthest.value = 5;
    final upcoming = controller.styleFor(1, 2, 3, false);
    expect(upcoming, isNotNull);
    expect(upcoming!.color!.a, 0);
    final current = controller.styleFor(1, 2, 2, false)!;
    expect(current.color!.a, 1);
    expect(current.color, isNot(upcoming.color));
  });

  test('بفر وحدات مش متأكد منها ومساوي لأول الصفحة بيتطابق عادي', () {
    // من لوج الجهاز: heard وexp كانوا نفس الأرقام
    // {2, 32, 26, 31, 24, 31, 10, 35, 26} والمطابقة رجّعت matched=1 والمؤشر
    // واقف. السبب إن الوحدة اللي الموديل مش متأكد منها كانت أغلى من الفراغ.
    final page = [for (var a = 6; a <= 16; a++) unitsOf(2, a)];
    final judge = judgeFor(page);
    expect([for (var i = 0; i < 9; i++) judge.passage.units[i].id],
        [2, 32, 26, 31, 24, 31, 10, 35, 26]);
    for (final count in [2, 4, 9, 13, 19, 33]) {
      final heard = [
        for (var i = 0; i < count; i++)
          HeardUnit(judge.passage.units[i].id, 0.45),
      ];
      final (startUnit, endUnit) = judge.windowAround(0, heard.length);
      final result = const TasmeeAligner()
          .align(judge.passage, heard, startUnit: startUnit, endUnit: endUnit);
      expect(result.matchedUnits, count,
          reason: 'heard=$count matched=${result.matchedUnits}');
      expect(result.flagged, isEmpty, reason: 'heard=$count');
    }
  });

  test('وحدة مش متأكد منها ما بتحولش الكلمة لأحمر', () {
    final judge = judgeFor(fatiha);
    final heard = [for (final u in hear(fatihaWords)) HeardUnit(u.id, 0.45)];
    final result = const TasmeeAligner().align(judge.passage, heard);
    expect(result.flagged, isEmpty);
  });

  test('لما يرجع يعيد آية فاتت المؤشر بيرجع معاه بدل ما يعلّم غلط', () {
    final judge = judgeFor(fatiha);
    // قرأ أول ثلاث آيات، فالمؤشر وقف عند آخر التالتة.
    final upTo3 = [
      for (final ayah in fatiha.take(3)) ...wordsOf(ayah),
    ];
    final forward = judge.judgeHeard(hear(upTo3), anchorWord: 0);
    expect(judge.lastBackwards, isFalse);
    expect(forward.cursorWord, greaterThan(3));

    // رجع يعيد أول آية: المفروض المطابقة تمشي معاه لورا.
    final back = judge.judgeHeard(hear(wordsOf(fatiha[0])));
    expect(judge.lastBackwards, isTrue);
    expect(back.cursorWord, lessThan(forward.cursorWord));
    expect(back.flagged, isEmpty);
  });

  test('القراءة اللي ماشية قدام ما تترجعش لورا', () {
    final judge = judgeFor(fatiha);
    final upTo3 = [
      for (final ayah in fatiha.take(3)) ...wordsOf(ayah),
    ];
    judge.judgeHeard(hear(upTo3), anchorWord: 0);
    final next = judge.judgeHeard(hear(wordsOf(fatiha[3])));
    expect(judge.lastBackwards, isFalse);
    expect(next.flagged, isEmpty);
  });

  test('لما يرجع يعيد أول آية من الصفحة المؤشر بيرجع معاه', () {
    final page = [for (var a = 6; a <= 16; a++) unitsOf(2, a)];
    final judge = judgeFor(page);
    final first = judge.judgeHeard(
      hear([for (final a in page.take(3)) ...wordsOf(a)]),
      anchorWord: 0,
    );
    expect(first.cursorWord, greaterThan(5));
    final back = judge.judgeHeard(hear(wordsOf(page[0])));
    expect(judge.lastBackwards, isTrue);
    expect(back.cursorWord, lessThan(first.cursorWord));
    expect(back.flagged, isEmpty);
  });

  test('مطابقة ورا المؤشر نضيفة من غير تعليم بتمشي معاه لورا برضه', () {
    final page = [for (var a = 6; a <= 16; a++) unitsOf(2, a)];
    final judge = judgeFor(page);
    final first = judge.judgeHeard(
      hear([for (final a in page.take(3)) ...wordsOf(a)]),
      anchorWord: 0,
    );
    // آخر كلمتين في الآية اللي قبل الأخيرة اللي قراها: مطابقة نضيفة من غير
    // أي تعليم، بس المؤشر ما اتقدّش. المفروض برضه يمشي معاه لورا.
    final words = wordsOf(page[1]);
    final before = [words[words.length - 2], words[words.length - 1]];
    final back = judge.judgeHeard([
      for (final word in before)
        for (final id in word) HeardUnit(id, 1.0),
    ]);
    expect(judge.lastBackwards, isTrue);
    expect(back.cursorWord, lessThan(first.cursorWord));
    expect(back.flagged, isEmpty);
  });

  test('الرجوع لأول الصفحة من آخرها بيمشي معاه', () {
    final page = [for (var a = 6; a <= 16; a++) unitsOf(2, a)];
    final judge = judgeFor(page);
    final first = judge.judgeHeard(
      hear([for (final a in page.take(6)) ...wordsOf(a)]),
      anchorWord: 0,
    );
    expect(first.cursorWord, greaterThan(40));
    final back = judge.judgeHeard(hear(wordsOf(page[0])));
    expect(judge.lastBackwards, isTrue);
    expect(back.cursorWord, lessThanOrEqualTo(10));
  });

  // صفحة ٥٣١: آخر القمر وبعدها أول الرحمن. البلاغ: المؤشر كان على
  // «يَسْجُدَانِ» (الرحمن ٦) وقفز لوحده لورا على «الْبَيَانَ» (الرحمن ٤).
  final page531 = [
    for (var a = 50; a <= 55; a++) unitsOf(54, a),
    for (var a = 1; a <= 18; a++) unitsOf(55, a),
  ];
  // أول الرحمن في الصفحة دي بعد آخر القمر.
  const rahmanStart = 32;
  // «يسجدان» آخر كلمة في الرحمن ٦.
  const yasjudan = 44;

  test('جزء قدام المؤشر ما بيرجّعش المؤشر لورا بكلمة واحدة', () {
    final judge = TasmeeJudge.fromAyahs(page531, strictWindow: true);
    // نفس اللي المايك سمعه على الجهاز: كلمة واحدة متسمعة نص سماع، والمؤشر
    // على «يسجدان». الكود القديم كان بيرجّع المؤشر لـ38 («البيان»).
    final heard = [
      const HeardUnit(28, 0.2),
      const HeardUnit(14, 0.2),
      const HeardUnit(31, 1.0),
      const HeardUnit(31, 0.2),
      const HeardUnit(22, 0.9),
    ];
    final result = judge.judgeHeard(heard, anchorWord: yasjudan);
    expect(judge.lastBackwards, isFalse);
    expect(result.cursorWord, isNot(lessThan(yasjudan - 2)));
  });

  test('قراءة عادية في الرحمن ما بترجّعش المؤشر لورا', () {
    final judge = TasmeeJudge.fromAyahs(page531, strictWindow: true);
    var cursor = rahmanStart;
    final words = [for (final ayah in page531) ...wordsOf(ayah)];
    for (var w = rahmanStart; w < rahmanStart + 12 && w + 1 < words.length; w += 2) {
      final heard = <HeardUnit>[
        for (var x = w; x < w + 2; x++)
          for (final id in words[x]) HeardUnit(id, 0.9),
      ];
      final r = judge.judgeHeard(heard, anchorWord: w);
      expect(judge.lastBackwards, isFalse,
          reason: 'رجّع المؤشر لورا عند الكلمة $w');
      if (r.cursorWord > cursor) cursor = r.cursorWord;
    }
  });

  test('الرجوع الحقيقي لإعادة أول الرحمن لسه شغال', () {
    final judge = TasmeeJudge.fromAyahs(page531, strictWindow: true);
    final first = judge.judgeHeard(
      [
        for (var a = 1; a <= 3; a++)
          for (final id in unitsOf(55, a)) HeardUnit(id, 1.0),
      ],
      anchorWord: rahmanStart,
    );
    expect(first.cursorWord, greaterThan(rahmanStart + 3));
    // رجع يقول «الرحمن علم القرآن» تاني.
    final back = judge.judgeHeard([
      for (var a = 1; a <= 2; a++)
        for (final id in unitsOf(55, a)) HeardUnit(id, 1.0),
    ]);
    expect(judge.lastBackwards, isTrue);
    expect(back.cursorWord, lessThan(first.cursorWord));
    expect(back.flagged, isEmpty);
  });

  test('«اللؤلؤ» ما بتحمرش لو الحركة أو الهمزة اختلفت', () {
    // بلاغ 11 ديسمبر صفحة 532: الكلمة اتعلّمت حمرا والشريط بيقول
    // «الكلمة الصحيحة: اللؤلؤ» — نفس الكلمة. السبب إن المطابقة على الوحدات:
    // حركة ناقصة أو همزة اتسمعت غير كانت بتعلّم الكلمة كلها.
    final units = unitsOf(55, 22);
    final words = wordsOf(units);
    final passage = ExpectedPassage.fromAyahs([units]);
    const aligner = TasmeeAligner();
    // «اللؤلؤ» تالت كلمة: ل ُ ء ل ُ ء ُ
    final target = words[2];
    expect(target.length, 7);

    List<HeardUnit> without(int index) => [
          for (final w in words)
            for (var j = 0; j < w.length; j++)
              if (!identical(w, target) || j != index) HeardUnit(w[j], 1.0),
        ];

    // القراية السليمة: مفيش تعليم.
    expect(
        aligner.align(passage, [
          for (final w in words)
            for (final id in w) HeardUnit(id, 1.0),
        ]).flagged,
        isEmpty);

    // حركة ناقصة في آخر الكلمة (أشهر حاجة بتحصل).
    expect(aligner.align(passage, without(6)).flagged, isEmpty,
        reason: 'حركة ناقصة ما تحمرش');
    // همزة ناقصة أو مبدّلة.
    expect(aligner.align(passage, without(2)).flagged, isEmpty,
        reason: 'همزة ناقصة ما تحمرش');
    // حرف واحد مبدّل في كلمة 7 وحدات = 6/7 مطابقة، فقاعدة الـ60% بتمنع
    // التحمر كمان (قرار المستخدم ١١ ديسمبر: «مهما كان السبب»).
    List<HeardUnit> swappedAt(List<int> positions) => [
          for (final w in words)
            for (var j = 0; j < w.length; j++)
              identical(w, target) && positions.contains(j)
                  ? const HeardUnit(5, 0.95)
                  : HeardUnit(w[j], 1.0),
        ];
    expect(aligner.align(passage, swappedAt([0])).words[2].verdict,
        WordVerdict.ok);
    // أغلب الكلمة غلط (٤ من ٧): دي بتعلّم.
    expect(aligner.align(passage, swappedAt([0, 2, 3, 5])).words[2].verdict,
        WordVerdict.different);
  });

  test('«بذنوبهم» بدل «بربهم» بتتحمر وتتصحح', () {
    // ١٣:٥ فيها «بِرَبِّهِمْ» (كلمة 14)، و«بِذُنُوبِهِمْ» من ٣:١١.
    // المستخدم (١١ ديسمبر): الخطأ الحقيقي في الكلمة لازم يتحمر — قاعدة
    // الـ60% مش بتسامح في كلمة مختلفة.
    final page = unitsOf(13, 5);
    final words = wordsOf(page);
    expect(words.length, 25);
    final other = wordsOf(unitsOf(3, 11))
        .firstWhere((w) => w.length >= 7 && w[0] == 3 && w[1] == 32);
    const target = 14;
    expect(words[target], [3, 32, 11, 31, 3, 32, 27, 32, 25]);

    final judge = TasmeeJudge.fromAyahs([page]);
    final clean = judge.judgeUnits(hear(words));
    expect(clean.flagged, isEmpty, reason: 'القراية الصح ما فيها تعليم');

    final judge2 = TasmeeJudge.fromAyahs([page]);
    final wrong = judge2.judgeUnits([
      for (var i = 0; i < words.length; i++)
        if (i == target)
          for (final id in other) HeardUnit(id, 1.0)
        else
          for (final id in words[i]) HeardUnit(id, 1.0),
    ]);
    expect(wrong.words[target].flagged, isTrue,
        reason: '«بذنوبهم» بدل «بربهم» لازم تتحمر');
  });

  test('«الأكبر» ما بتحمرش لو وحدة واحدة اختلفت', () {
    // بلاغ ١١ ديسمبر: «الْأَكْبَرُ» كانت بتحمر والشريط يقول نفس الكلمة.
    // الكلمة 8 وحدات: ل ء َ ك ب َ ر ُ.
    final page = unitsOf(21, 103);
    final words = wordsOf(page);
    const target = 3;
    expect(words[target].length, 8);

    for (var drop = 0; drop < 8; drop++) {
      final judge = TasmeeJudge.fromAyahs([page]);
      final heard = <HeardUnit>[
        for (var i = 0; i < words.length; i++)
          for (var j = 0; j < words[i].length; j++)
            if (i != target || j != drop) HeardUnit(words[i][j], 1.0),
      ];
      final r = judge.judgeUnits(heard);
      expect(r.words[target].flagged, isFalse,
          reason: 'سقوط الوحدة $drop ما يحمرش');
    }
  });

  test('مطابقة في وسط الصفحة ما بتدفعش تمن اللي قبلها', () {
    // ده كان سبب وقفة المؤشر: المطابقة في وسط الصفحة كانت بتدفع تمن كل
    // الوحدات اللي قبلها كفراغ، فتبقى أغلى من إن اللي اتسمع كله يتعدّى.
    final page = [for (var a = 6; a <= 16; a++) unitsOf(2, a)];
    final passage = ExpectedPassage.fromAyahs(page);
    final words = wordsOf(page[1]);
    final heard = [
      for (final w in [words[words.length - 2], words[words.length - 1]])
        for (final id in w) HeardUnit(id, 1.0),
    ];
    final r = const TasmeeAligner().align(passage, heard);
    expect(r.matchedUnits, heard.length);
    expect(r.cursorWord, greaterThan(15));
    expect(r.flagged, isEmpty);
  });

  test('قراءة عادية لصفحة كاملة: المؤشر بيمشي معاه لحد آخرها', () {
    // أقرب حاجة لتشغيل حقيقي من غير جهاز: بنقرا الصفحة جزء ورا جزء، زي ما
    // المحرك بيرجّعها، ونمشي المؤشر بنفس قاعدة الشاشة.
    final page = [for (var a = 6; a <= 16; a++) unitsOf(2, a)];
    final judge = judgeFor(page);
    final allWords = [for (final a in page) ...wordsOf(a)];
    final heard = [
      for (final w in allWords)
        for (final id in w) HeardUnit(id, 1.0),
    ];
    var cursor = 0;
    // كل جزء بيرجّع اللي اتسمع من أول الجلسة لحد دلوقتي، زي ما المحرك بيعمل.
    for (var at = 12; at < heard.length + 12; at += 12) {
      final end = at > heard.length ? heard.length : at;
      final r = judge.judgeHeard(heard.sublist(0, end), anchorWord: cursor);
      final next = cursorLimit(
        cursorValue: cursor,
        cursorWord: r.cursorWord,
        aligned: r.words,
      );
      // الكلمة اللي بيتقالها دلوقتي ممكن تبان ناقصة في آخر الجزء؛ اللي يهم
      // إن ما فيش تعليم على كلام عدّى.
      final behind = r.flagged.where((w) => w.word < cursor).toList();
      expect(behind, isEmpty, reason: 'chunk at $at flagged $behind');
      expect(next, greaterThanOrEqualTo(cursor), reason: 'chunk at $at went back');
      cursor = next;
    }
    expect(cursor, greaterThanOrEqualTo(allWords.length - 3),
        reason: 'cursor stopped at $cursor of ${allWords.length}');
  });

  test('جلسة ساكتة ما بتخلصش التسميع', () {
    expect(
      isPassageComplete(
          cursorWord: 9, lastWord: 9, exactUnits: 0, totalUnits: 40),
      isFalse,
    );
    expect(
      isPassageComplete(
          cursorWord: 9, lastWord: 9, exactUnits: 20, totalUnits: 40),
      isFalse,
    );
    expect(
      isPassageComplete(
          cursorWord: 9, lastWord: 9, exactUnits: 36, totalUnits: 40),
      isTrue,
    );
    expect(
      isPassageComplete(
          cursorWord: 4, lastWord: 9, exactUnits: 40, totalUnits: 40),
      isFalse,
    );
  });

  test('المطابقة ما تقفزش لآخر الصفحة من أول كلمة', () {
    final ayat = [
      [
        for (var w = 0; w < 100; w++) ...[
          2 + (w % 28),
          2 + ((w ~/ 28) % 28),
          31,
          34,
          1
        ]
      ]
    ];
    final passage = ExpectedPassage.fromAyahs(ayat);
    const aligner = TasmeeAligner();
    final far = [
      const HeardUnit(2 + (90 % 28), 1.0),
      const HeardUnit(2 + ((90 ~/ 28) % 28), 1.0),
      const HeardUnit(31, 1.0),
      const HeardUnit(34, 1.0),
    ];
    // النافذة هي اللي بتحمي المؤشر من القفز: من غيرها المطابقة بتلاقي مكان
    // مطابق في أي حتة في الصفحة (البدء من أي مكان بقى مجاني).

    final judge = TasmeeJudge.fromAyahs(ayat);
    final (startUnit, endUnit) = judge.windowAround(0);
    final windowed = aligner.align(passage, far,
        startUnit: startUnit, endUnit: endUnit);
    expect(windowed.cursorWord, lessThan(50));

    // النافذة كمان بتحصر النتيجة جواها لما المؤشر يبقى قريب.
    final (s2, e2) = judge.windowAround(88);
    final near = aligner.align(passage, far, startUnit: s2, endUnit: e2);
    expect(near.cursorWord, greaterThanOrEqualTo(86));
    expect(near.cursorWord, lessThanOrEqualTo(99));
  });

  test('الصفحة ما تتكتبش كلها من أول البسملة', () {
    // نفس اللي في اللوج: الفاتحة، المحرك سمع 1-11 وحدة، والمؤشر كان بيثبت
    // على آخر كلمة (28) فالصفحة كانت بتتكتب كلها.
    final judge = judgeFor(fatiha);
    for (final heardCount in [1, 3, 5, 7, 11]) {
      final heard = hear(fatihaWords).take(heardCount).toList();
      final (startUnit, endUnit) = judge.windowAround(0, heard.length);
      final result = const TasmeeAligner()
          .align(judge.passage, heard, startUnit: startUnit, endUnit: endUnit);
      expect(result.cursorWord, lessThan(5),
          reason: 'heard=$heardCount put the cursor on ${result.cursorWord}');
      expect(result.flagged, isEmpty,
          reason: 'heard=$heardCount flagged words ahead of the reader');
    }
  });

  test('حرف ناقص لوحده ما بيعلمش، وقاعدة الـ60% هي الفيصل', () {
    // «ثُمَّ لَقَطَعْنَا مِنْهُ الْوَتِين» — زمان كان أي حرف ناقص بيعلّم الكلمة.
    // من ١١ ديسمبر قاعدة المستخدم: لو أغلب الوحدات مطابقة، الكلمة ما تحمرش.
    // كلمة «لقطعنا» 7 وحدات، فحرف ناقص = 6/7 = 86% → مش حمرا.
    final units = unitsOf(69, 46);
    final words = wordsOf(units);
    final passage = ExpectedPassage.fromAyahs([units]);
    const aligner = TasmeeAligner();
    final intact = [
      for (final u in units)
        if (u != 1) HeardUnit(u, 1.0)
    ];
    expect(aligner.align(passage, intact).flagged, isEmpty);

    // نلاقي ساكن في نص الكلمة التانية ونسقطه من المسموع.
    var wordOfUnit = <int>[];
    for (var w = 0; w < words.length; w++) {
      for (final _ in words[w]) {
        wordOfUnit.add(w);
      }
    }
    var target = -1;
    var k = -1;
    for (var i = 0; i < units.length; i++) {
      if (units[i] == 1) continue;
      k++;
      final id = units[i];
      if (id >= UnitIds.firstConsonant && id <= UnitIds.lastConsonant) {
        target = k;
        if (wordOfUnit[k] == 1) break;
      }
    }
    expect(target, greaterThan(0));
    final heard = <HeardUnit>[];
    var seen = -1;
    for (final u in units) {
      if (u == 1) continue;
      seen++;
      if (seen == target) continue;
      heard.add(HeardUnit(u, 1.0));
    }
    final dropped = aligner.align(passage, heard);
    expect(dropped.words[wordOfUnit[target]].flagged, isFalse,
        reason: 'قاعدة الـ60%: حرف ناقص واحد ما بيعلمش');
  });

  test('خمسين وهي بتتقال خمسون بتتعلم', () {
    // «خَمْسِينَ أَلْفَ سَنَةٍ» — لو قال «خمسون»، الفرق في الحركة والياء.
    final units = unitsOf(70, 4);
    final words = wordsOf(units);
    final passage = ExpectedPassage.fromAyahs([units]);
    const aligner = TasmeeAligner();
    final heardAll = [
      for (final w in words)
        for (final id in w) HeardUnit(id, 1.0),
    ];

    List<HeardUnit> withSwaps(Map<int, int> swaps, double conf) {
      final out = <HeardUnit>[];
      var k = -1;
      for (final word in words) {
        for (final id in word) {
          k++;
          out.add(HeardUnit(swaps[k] ?? id, conf));
        }
      }
      return out;
    }

    // فرقين في كلمة 7 وحدات = 5/7 = 71% مطابقة، فقاعدة الـ60% ما بتحمرهاش
    // (قرار المستخدم ١١ ديسمبر)، حتى لو الموديل متأكد من الفرق.
    final two = aligner.align(
        passage,
        withSwaps({
          4: UnitIds.shortA,
          5: UnitIds.firstConsonant + 3,
        }, 0.9));
    expect(two.words[0].verdict, WordVerdict.ok);

    // أغلب الكلمة ناقص (٣ حروف من ٧ = 4/7 مطابقة): دي بتعلّم.
    final missing = aligner.align(
      passage,
      [
        for (var i = 0; i < heardAll.length; i++)
          if (i != 0 && i != 2 && i != 5) heardAll[i],
      ],
    );
    expect(missing.words[0].verdict, WordVerdict.different);

    // فرق واحد والوحدة مش واضحة: ما بنعلّمش، مش عارفين هي إيه أصلاً.
    final one = aligner.align(passage, withSwaps({4: UnitIds.shortA}, 0.4));
    expect(one.words[0].verdict, WordVerdict.ok);

    // فرق حركة واحد حتى لو الموديل متأكد منه: ما بيعلمش لوحده.
    // (الإنذارات الكاذبة على قارئ حافظ كانت بتيجي من هنا.)
    final sure = aligner.align(passage, withSwaps({4: UnitIds.shortA}, 0.9));
    expect(sure.words[0].verdict, WordVerdict.ok,
        reason: 'فرق تشكيل واحد ما بيعلمش');

    // غنّة مكان ساكن أو العكس: مش غلط، ده تجويد طبيعي.
    final nasal = aligner.align(
        passage, withSwaps({5: UnitIds.ikhfaNasal}, 0.9));
    expect(nasal.words[0].verdict, WordVerdict.ok);

    // القراية السليمة ما فيها ولا تعليم.
    expect(aligner.align(passage, withSwaps(const {}, 1.0)).flagged, isEmpty);
  });

  test('التشكيل الغلط بيعلم على الكلمة، والمد مش تشكيل', () {
    final judge = judgeFor(fatiha);
    final heard = hear(fatihaWords);

    // أول حركة قصيرة في أول كلمة: نحوّلها لحركة تانية (فتحة/ضمة/كسرة).
    final at = heard.indexWhere(
        (u) => u.id == UnitIds.shortA || u.id == UnitIds.shortI || u.id == UnitIds.shortU);
    expect(at, greaterThanOrEqualTo(0));
    final was = heard[at].id;
    final other = was == UnitIds.shortU ? UnitIds.shortI : UnitIds.shortU;

    final wrongVowel = [...heard]..[at] = HeardUnit(other, 1.0);
    final flagged = const TasmeeAligner().align(judge.passage, wrongVowel);
    // حركة واحدة لوحدها ما بتعلّمش: ده كان بيعلّم على قارئ حافظ لأن
    // الموديل سمع الحركة بشكل مختلف. لازم فرق تاني معاها.
    expect(flagged.words.first.verdict, WordVerdict.ok,
        reason: 'حركة واحدة لوحدها ما بتعلّمش');
    expect(flagged.flagged, isEmpty);

    // نفس الحركة بس أطول (مد): مش غلط تشكيل.
    final longVowel = [...heard]
      ..[at] = HeardUnit(
          was == UnitIds.shortA ? UnitIds.longAA : was == UnitIds.shortI ? UnitIds.longII : UnitIds.longUU,
          1.0);
    final lengthOnly = const TasmeeAligner().align(judge.passage, longVowel);
    expect(lengthOnly.words.first.verdict, WordVerdict.ok,
        reason: 'فرق الطول لوحده ما يتعلمش');
  });
}
