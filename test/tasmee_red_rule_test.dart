import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_align.dart';

/// قاعدة الأحمر: «مختلفة» والمؤشر عدّاها بكلمتين = غلطة اتأكدت.
/// «متقالتش» ما تحمرش بالمسافة (المحرك بيسقط كلمات كتير في التسجيل الحقيقي).
void main() {
  test('كلمة مختلفة والمؤشر عدّاها بكلمتين → أحمر', () {
    expect(redByDistance(verdict: WordVerdict.different, passedBy: 2), isTrue);
    expect(redByDistance(verdict: WordVerdict.different, passedBy: 3), isTrue);
  });

  test('كلمة متقالتش ما تحمرش بالمسافة', () {
    expect(redByDistance(verdict: WordVerdict.notRecited, passedBy: 3), isFalse);
  });

  test('الكلمة اللي المؤشر لسه عندها أو بعدها بكلمة ما تحمرش', () {
    expect(redByDistance(verdict: WordVerdict.different, passedBy: 0), isFalse);
    expect(redByDistance(verdict: WordVerdict.different, passedBy: 1), isFalse);
  });
}
