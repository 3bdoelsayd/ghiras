import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';

/// شكل الصفحة في التسميع: اللي قراه مكتوب أسود، واللي بيقوله دلوقتي خضرا،
/// واللي لسه ماوصلوش مخفي، والغلط أحمر.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  TasmeeController controllerWith(int cursorValue, {int? furthestValue}) {
    final c = TasmeeController(1);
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
}
