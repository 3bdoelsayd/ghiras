import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_align.dart';

AlignedWord word(int index, {int units = 6, int? exact}) => AlignedWord(
      word: index,
      ayah: 0,
      wordInAyah: 0,
      verdict: WordVerdict.ok,
      cost: 0,
      units: units,
      substituted: 0,
      deleted: 0,
      matched: exact ?? units,
      exact: exact ?? units,
    );

/// لما كلمة عليها خطأ تتقرأ صح، المؤشر لازم يعدّيها. قبل كده كان بيفضل واقف
/// عليها والشريط يقول «صحيح! كمّل» — وهو يعيد الكلمة والمؤشر مايتحركش.
void main() {
  test('المؤشر بيعدّي الكلمة اللي اتصلّح خطأها', () {
    expect(
      cursorAfterClearedError(cursorValue: 4, pos: 4, wordCount: 20),
      5,
    );
  });

  test('لو المؤشر عدّى الكلمة خلاص، مايرجعش لورا', () {
    expect(
      cursorAfterClearedError(cursorValue: 9, pos: 4, wordCount: 20),
      9,
    );
  });

  test('آخر كلمة في الصفحة: المؤشر بيقف عند آخرها', () {
    expect(
      cursorAfterClearedError(cursorValue: 19, pos: 19, wordCount: 20),
      20,
    );
  });

  test('موضع برّه الصفحة مايحركش المؤشر', () {
    expect(
      cursorAfterClearedError(cursorValue: 3, pos: 25, wordCount: 20),
      3,
    );
  });

  // بلاغ 11 ديسمبر: المؤشر عدّى آيات 21 و22 و23 وهو ما قرأهاش. السبب كان
  // إن القفزة كانت مسموحة لو تلتمين وحدات المدى اتسمعت، حتى لو كلمات في
  // النص من غير أي دليل.
  test('الجزء الواحد ما بيعديش ٥ كلمات', () {
    // ١٢ ديسمبر: المؤشر كان بيقفز آية كاملة وآيتين وهو لسه ما وصلهم. السقف
    // بقى ٥ كلمات في الجزء الواحد مهما كان الدليل اللي قدامه.
    final aligned = [
      for (var i = 0; i < 20; i++)
        word(i, exact: (i == 5 || i == 6) ? 0 : 6),
    ];
    expect(cursorLimit(cursorValue: 4, cursorWord: 12, aligned: aligned), 9);
  });

  test('كلمات من غير دليل: المؤشر بيعديها لحد ٥ ورا بعض', () {
    // المحرك بيسقط كلمات وظيفية كتير، فالتوقف عند أول سقوط بيجمّد التسميع.
    // السماح ٥ كلمات ورا بعض، وأكتر من كده معناه كلام مش متسمع.
    final three = [
      for (var i = 0; i < 20; i++)
        word(i, exact: (i == 5 || i == 6 || i == 7) ? 0 : 6),
    ];
    expect(cursorLimit(cursorValue: 4, cursorWord: 9, aligned: three), 9);

    // خمسة ورا بعض وسقف الجزء خمسة: ما فيش دليل قبل السقف، فالمؤشر بيفضل.
    final five = [
      for (var i = 0; i < 20; i++)
        word(i, exact: (i >= 5 && i <= 9) ? 0 : 6),
    ];
    expect(cursorLimit(cursorValue: 4, cursorWord: 14, aligned: five), 4);

    // ستة ورا بعض: ده كلام مش متسمع خالص، بنقف عنده.
    final six = [
      for (var i = 0; i < 20; i++)
        word(i, exact: (i >= 5 && i <= 10) ? 0 : 6),
    ];
    expect(cursorLimit(cursorValue: 4, cursorWord: 14, aligned: six), 4);
  });

  test('بعد جزئين من غير حركة: قفزة إنقاذ مسموحة', () {
    final aligned = [
      for (var i = 0; i < 20; i++)
        word(i, exact: (i == 5 || i == 6 || i == 7) ? 0 : 6),
    ];
    // القفزة مسموحة بس بسقف الجزء (٥ كلمات) — مش لآخر الصفحة.
    expect(
      cursorLimit(
          cursorValue: 4, cursorWord: 12, aligned: aligned, stuckChunks: 2),
      9,
    );
  });

  test('الكشف بيعدي الكلمات اللي ما اتسمعتش لحد ٥ ورا بعض', () {
    final words = [
      for (var i = 0; i < 20; i++)
        word(i, exact: (i == 5 || i == 6 || i == 7) ? 0 : 6),
    ];
    final result = AlignmentResult(
      words: words,
      cursorWord: 12,
      matchedUnits: 102,
      totalCost: 0,
      touchedBandEdge: false,
    );
    expect(
      furthestReached(result: result, cursorValue: 12, currentFurthest: 3),
      12,
    );

    // ستة ورا بعض: الكشف بيقف قبلهم.
    final six = [
      for (var i = 0; i < 20; i++)
        word(i, exact: (i >= 5 && i <= 10) ? 0 : 6),
    ];
    final result2 = AlignmentResult(
      words: six,
      cursorWord: 14,
      matchedUnits: 90,
      totalCost: 0,
      touchedBandEdge: false,
    );
    expect(
      furthestReached(result: result2, cursorValue: 14, currentFurthest: 3),
      4,
    );
  });

  // قاعدة عدم التوقف (١١ ديسمبر): «واقف عند الموت ومش بيكمل».
  test('heard بيزيد والمؤشر واقف ٦ أجزاء: لازم يتخطى ويكمل', () {
    var stall = 0;
    var cursor = 11;
    for (var chunk = 0; chunk < 10; chunk++) {
      // الكلام بيزيد كل جزء، والمؤشر مش بيتحرك.
      final grew = true;
      if (shouldForceSkip(stallChunks: stall, heardGrew: grew)) {
        stall = 0;
        cursor++;
        continue;
      }
      stall++;
    }
    expect(cursor, greaterThan(11), reason: 'المؤشر لازم يعدّي الكلمة');
    expect(stall, lessThan(maxStallChunks));
  });

  test('السكوت ما بيتخطاش الكلمة', () {
    // من غير كلام جديد مفيش تخطي: السكوت مش دليل على إنه قراها.
    expect(shouldForceSkip(stallChunks: 99, heardGrew: false), isFalse);
  });
}
