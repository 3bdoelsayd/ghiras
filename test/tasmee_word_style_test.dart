import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';

/// ألوان التسميع: أخضر للكلمة الصح، أحمر للغلط، شفاف للي لسه مااتقراش.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TasmeeController controllerWith(int cursorValue) {
    final c = TasmeeController(1);
    c.loading.value = false;
    c.words.add(TasmeeWord(1, 2, 2, false, 'x', text: 'x')..matchIndex = 5);
    c.words.add(TasmeeWord(1, 2, 3, false, 'y', text: 'y')..matchIndex = 6);
    c.words.add(TasmeeWord(1, 2, 4, false, 'z', text: 'z')..matchIndex = 7);
    c.cursor.value = cursorValue;
    return c;
  }

  test('الكلمة اللي اتقرأت صح بتبقى خضرا', () {
    final c = controllerWith(6);
    final done = c.styleFor(1, 2, 2, false)!;
    expect(done.color, TasmeeColors.correct);
    expect(done.backgroundColor, isNull);
  });

  test('الأخضر بيفتح في الوضع الليلي عشان يبان', () {
    final c = controllerWith(6);
    expect(c.styleFor(1, 2, 2, true)!.color, TasmeeColors.correctDark);
  });

  test('الكلمة الغلط لسه حمرا زي ما كانت', () {
    final c = controllerWith(6);
    c.errorPos.value = 6;
    final wrong = c.styleFor(1, 2, 3, false)!;
    expect(wrong.backgroundColor, TasmeeColors.wrong);
    expect(wrong.color, Colors.white);
  });

  test('المؤشر على الكلمة اللي بتتقال، واللي بعدها لسه مخفية', () {
    final c = controllerWith(6);
    final cursor = c.styleFor(1, 2, 3, false)!;
    expect(cursor.decoration, TextDecoration.underline);
    final upcoming = c.styleFor(1, 2, 4, false)!;
    expect(upcoming.color!.a, 0);
  });

  test('إعادة الصفحة من الأول بترجّع الكلمات مخفية تاني', () {
    final c = controllerWith(7);
    expect(c.styleFor(1, 2, 2, false)!.color, TasmeeColors.correct);
    c.reset();
    expect(c.cursor.value, 0);
    // الكلمة الأولى بقت هي المؤشر، واللي بعدها مخفية — الأخضر اتشال.
    expect(c.styleFor(1, 2, 3, false)!.color!.a, 0);
  });
}
