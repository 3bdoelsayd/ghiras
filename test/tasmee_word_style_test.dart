import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';

/// شكل الصفحة في التسميع: كلها مكتوبة أسود، والكلمة اللي بتتقال دلوقتي بس خضرا،
/// والغلط أحمر زي ما كان.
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

  test('الكلمة اللي بيتقراها دلوقتي هي الوحيدة الخضرا', () {
    final c = controllerWith(6);
    final current = c.styleFor(1, 2, 3, false)!;
    expect(current.color, TasmeeColors.correct);
    expect(current.decoration, isNot(TextDecoration.underline));
    // اللي قبلها رجعت أسود عادي.
    expect(c.styleFor(1, 2, 2, false)!.color, Colors.black);
  });

  test('اللي قدام المؤشر مكتوب عادي مش مخفي', () {
    final c = controllerWith(6);
    final upcoming = c.styleFor(1, 2, 4, false)!;
    expect(upcoming.color, Colors.black);
    expect(upcoming.color!.a, 1);
  });

  test('الأخضر بيفتح في الوضع الليلي عشان يبان', () {
    final c = controllerWith(6);
    expect(c.styleFor(1, 2, 3, true)!.color, TasmeeColors.correctDark);
    expect(c.styleFor(1, 2, 2, true)!.color, Colors.white);
  });

  test('الكلمة الغلط لسه حمرا زي ما كانت', () {
    final c = controllerWith(6);
    c.errorPos.value = 6;
    final wrong = c.styleFor(1, 2, 3, false)!;
    expect(wrong.backgroundColor, TasmeeColors.wrong);
    expect(wrong.color, Colors.white);
  });

  test('إعادة الصفحة من الأول بترجّع الأخضر على أول كلمة، والكتابة بتفضل', () {
    final c = controllerWith(7);
    expect(c.styleFor(1, 2, 4, false)!.color, TasmeeColors.correct);
    c.reset();
    expect(c.cursor.value, 0);
    // مفيش كلمة مخفية: اللي كان أخضر بقى أسود ومكتوب زي ما هو.
    expect(c.styleFor(1, 2, 4, false)!.color, Colors.black);
  });
}
