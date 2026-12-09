import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/tasmee/quran_lab_service.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_align.dart';

/// شكل الصفحة في التسميع: اللي قراه مكتوب أسود، واللي بيقوله دلوقتي خضرا،
/// واللي لسه ماوصلوش مخفي، والغلط أحمر.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // التسميع في الاختبار بيتعامل مع المحرك كمتاح، عشان نختبر شكل الكلمات.
  setUpAll(() => QuranLabService.keyOverride = 'test-key');

  TasmeeController controllerWith(int cursorValue,
      {int? furthestValue, bool revealAll = false, bool silent = false}) {
    final c = TasmeeController(1, revealAll: revealAll, silent: silent);
    c.loading.value = false;
    for (var i = 0; i < 4; i++) {
      c.words.add(TasmeeWord(1, 2, i + 1, false, 'w$i', text: 'w$i')
        ..matchIndex = i);
    }
    c.cursor.value = cursorValue;
    c.furthest.value = furthestValue ?? cursorValue;
    return c;
  }

  TextStyle styleAt(TasmeeController c, int i, {bool dark = false}) =>
      c.styleFor(1, 2, i + 1, dark)!;

  test('من غير مفتاح المحرك الصفحة بتتعرض كاملة، مفيش كلمة مخفية', () {
    // العطل اللي كان على الجهاز: من غير مفتاح، كل الكلمات بعد المؤشر كانت
    // مخفية فالصفحة تبان أرقام آيات بس.
    QuranLabService.keyOverride = '';
    try {
      final c = controllerWith(0);
      for (var i = 0; i < 4; i++) {
        expect(c.styleFor(1, 2, i + 1, false), isNull,
            reason: 'الكلمة $i لازم تتعرض بالنمط العادي');
      }
    } finally {
      QuranLabService.keyOverride = 'test-key';
    }
  });

  test('الصفحة بتفتح على أول كلمة بس، والباقي مخفي', () {
    final c = controllerWith(0);
    expect(styleAt(c, 0).color, TasmeeColors.correct);
    expect(styleAt(c, 1).color!.a, 0);
    expect(styleAt(c, 2).color!.a, 0);
  });

  test('الكلمة اللي اتقالت بتفضل مكتوبة أسود واللي بعدها بتظهر', () {
    final c = controllerWith(1);
    expect(styleAt(c, 0).color, Colors.black);
    expect(styleAt(c, 1).color, TasmeeColors.correct);
    expect(styleAt(c, 2).color!.a, 0);
  });

  test('مفيش كلمة قدام أبعد نقطة وصلها ظاهرة', () {
    final c = controllerWith(0, furthestValue: 1);
    expect(styleAt(c, 2).color!.a, 0);
    expect(styleAt(c, 3).color!.a, 0);
  });

  test('الرجوع لورا بيحرك الأخضر بس، ومبيمسحش اللي وصل له', () {
    final c = controllerWith(1, furthestValue: 3);
    expect(styleAt(c, 0).color, Colors.black);
    expect(styleAt(c, 1).color, TasmeeColors.correct);
    expect(styleAt(c, 2).color, Colors.black);
    expect(styleAt(c, 3).color, Colors.black);
  });

  test('وضع القراءة: النص كله ظاهر، مفيش كلمة مخفية قدامه', () {
    // «قراءة مع التصحيح» في صفحة المصحف: القرآن مكتوب وثابت من الأول.
    final c = controllerWith(1, furthestValue: 1, revealAll: true);
    for (var i = 0; i < 4; i++) {
      expect(styleAt(c, i).color!.a, 1,
          reason: 'الكلمة $i لازم تكون ظاهرة في وضع القراءة');
    }
    expect(styleAt(c, 0).color, Colors.black);
    expect(styleAt(c, 1).color, TasmeeColors.correct);
    expect(styleAt(c, 2).color, Colors.black);
    expect(styleAt(c, 3).color, Colors.black);
  });

  test('وضع القراءة: الغلط لسه أحمر زي التسميع', () {
    final c = controllerWith(1, revealAll: true);
    c.errorPos.value = 2;
    expect(styleAt(c, 2).backgroundColor, TasmeeColors.wrong);
  });

  test('وضع القراءة من غير صوت: مفيش إعادة للآية بصوت القارئ', () {
    final quiet = TasmeeController(1, silent: true);
    quiet.loading.value = false;
    quiet.errorPos.value = 0;
    quiet.replayErrorAyah();
    expect(quiet.message.value, isEmpty);

    final loud = TasmeeController(1);
    loud.loading.value = false;
    loud.errorPos.value = 0;
    loud.replayErrorAyah();
    expect(loud.message.value, contains('بسمّعك'));
  });

  test('الأخضر بيفتح في الوضع الليلي عشان يبان', () {
    final c = controllerWith(1);
    expect(styleAt(c, 1, dark: true).color, TasmeeColors.correctDark);
    expect(styleAt(c, 0, dark: true).color, Colors.white);
  });

  test('الكلمة الغلط لسه حمرا زي ما كانت', () {
    final c = controllerWith(1);
    c.errorPos.value = 1;
    final wrong = styleAt(c, 1);
    expect(wrong.backgroundColor, TasmeeColors.wrong);
    expect(wrong.color, Colors.white);
  });

  test('إعادة الصفحة بترجّع أول كلمة وبس', () {
    final c = controllerWith(3, furthestValue: 3);
    c.reset();
    expect(c.cursor.value, 0);
    expect(c.furthest.value, 0);
    expect(styleAt(c, 0).color, TasmeeColors.correct);
    expect(styleAt(c, 1).color!.a, 0);
  });

  AlignmentResult resultWith(List<int> matchedPerWord,
          {int lastWord = 9, List<int>? exactPerWord}) =>
      AlignmentResult(
        words: [
          for (var w = 0; w < matchedPerWord.length; w++)
            AlignedWord(
              word: w,
              ayah: 0,
              wordInAyah: w,
              verdict: WordVerdict.ok,
              cost: 0,
              units: 3,
              substituted: 0,
              deleted: 0,
              matched: matchedPerWord[w],
              exact: (exactPerWord ?? matchedPerWord)[w],
            ),
        ],
        cursorWord: lastWord,
        matchedUnits: 0,
        totalCost: 0,
        touchedBandEdge: false,
      );

  test('الكشف بيقف عند اللي اتسمع فعلاً مش عند المؤشر', () {
    // المؤشر وصل 9، بس آخر كلمة فيها وحدات مسموعة هي 4.
    final r = resultWith([3, 3, 3, 3, 3, 0, 0, 0, 0, 0]);
    expect(furthestReached(result: r, cursorValue: 9, currentFurthest: 0), 4);
  });

  test('مفيش كشف قدام المؤشر مهما اتسمع', () {
    final r = resultWith([3, 3, 3, 3, 3, 3, 3, 3, 3, 3]);
    expect(furthestReached(result: r, cursorValue: 2, currentFurthest: 0), 2);
  });

  test('الكشف ما بيرجعش لورا لما يرجع يعيد', () {
    final r = resultWith([3, 3, 0, 0], lastWord: 1);
    expect(furthestReached(result: r, cursorValue: 1, currentFurthest: 3), 3);
  });

  test('المؤشر ما بيعديش آخر كلمة فيها دليل', () {
    // المطابقة راحت لآخر الصفحة، بس آخر كلمة فيها وحدات مسموعة هي 4.
    final words = resultWith([3, 3, 3, 3, 3, 0, 0, 0, 0, 0]).words;
    expect(cursorLimit(cursorValue: 1, cursorWord: 9, aligned: words), 4);
  });

  test('قفزة على كلام ما اتسمعش ممنوعة', () {
    final words = resultWith([3, 3, 0, 0, 0, 0, 0, 0, 0, 3]).words;
    expect(cursorLimit(cursorValue: 1, cursorWord: 9, aligned: words), 1);
  });

  test('التبديل مش دليل: المؤشر ما بيمشيش على كلام ما اتقالش صح', () {
    final words = resultWith([3, 3, 3, 3, 3, 3],
            exactPerWord: [3, 3, 0, 0, 0, 0])
        .words;
    expect(cursorLimit(cursorValue: 1, cursorWord: 5, aligned: words), 1);
  });

  test('مطابقة بعيدة ما بتنطّش المؤشر لآخر الصفحة في جزء واحد', () {
    // كلمتين بس ورا المؤشر عليهم دليل، ومطابقة بعيدة في آخر الصفحة.
    final matched = List<int>.filled(80, 0);
    matched[0] = 3;
    matched[1] = 3;
    matched[2] = 3;
    for (var i = 60; i < 80; i++) {
      matched[i] = 3;
    }
    final words = resultWith(matched, lastWord: 79).words;
    expect(cursorLimit(cursorValue: 1, cursorWord: 79, aligned: words),
        lessThan(10));
  });

  test('كلمة اتخطّاها واحدة ما بتوقفش التقدم', () {
    final words = resultWith([3, 3, 3, 0, 3, 3, 3, 3, 3, 3]).words;
    expect(cursorLimit(cursorValue: 1, cursorWord: 9, aligned: words), 9);
  });
}
