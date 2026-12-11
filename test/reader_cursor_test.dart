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
  test('المؤشر ما بيعديش أكتر من كلمتين من غير دليل', () {
    final aligned = [
      for (var i = 0; i < 20; i++)
        word(i, exact: (i == 5 || i == 6) ? 0 : 6),
    ];
    expect(cursorLimit(cursorValue: 4, cursorWord: 12, aligned: aligned), 12);
  });

  test('تلات كلمات من غير دليل: المؤشر بيقف عندهم', () {
    final aligned = [
      for (var i = 0; i < 20; i++)
        word(i, exact: (i == 5 || i == 6 || i == 7) ? 0 : 6),
    ];
    expect(cursorLimit(cursorValue: 4, cursorWord: 12, aligned: aligned), 4);
  });

  test('بعد جزئين من غير حركة: قفزة إنقاذ مسموحة', () {
    final aligned = [
      for (var i = 0; i < 20; i++)
        word(i, exact: (i == 5 || i == 6 || i == 7) ? 0 : 6),
    ];
    expect(
      cursorLimit(
          cursorValue: 4, cursorWord: 12, aligned: aligned, stuckChunks: 2),
      12,
    );
  });

  test('الكشف بيقف عند أول كلمة ما اتسمعتش', () {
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
      furthestReached(
          result: result, cursorValue: 12, currentFurthest: 3),
      4,
    );
  });
}
