import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';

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
}
