import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/tasmee/quran_lab_service.dart';

/// زرار التخطي: بيعدّي كلمة واحدة، بيكمّل الشوط، وما بيعلّمش على الكلمة.
void main() {
  setUpAll(() => QuranLabService.keyOverride = 'test-key');

  TasmeeController controller() {
    final c = TasmeeController(1);
    Get.put(c);
    return c;
  }

  tearDown(() => Get.reset());

  test('التخطي بيحرك المؤشر كلمة واحدة لقدام', () {
    final c = controller();
    // بنحمّل صفحة صغيرة من غير محرك.
    c.loadWordsForTest(const [
      ['قل', 'هو', 'الله', 'احد'],
      ['الله', 'الصمد'],
    ]);
    expect(c.cursor.value, 0);
    c.skipWord();
    expect(c.cursor.value, 1);
    c.skipWord();
    expect(c.cursor.value, 2);
    expect(c.wasSkipped(0), isTrue);
    expect(c.wasSkipped(1), isTrue);
  });

  test('التخطي ما بيوقفش الشوط ولا بيسجّل خطأ', () {
    final c = controller();
    c.loadWordsForTest(const [
      ['قل', 'هو', 'الله'],
    ]);
    c.skipWord();
    expect(c.errorPos.value, isNull, reason: 'التخطي مش خطأ');
    expect(c.listening.value, isFalse, reason: 'الشوط ما اتوقفش بسببه');
  });

  test('آخر كلمة ما بيتخطاهاش', () {
    final c = controller();
    c.loadWordsForTest(const [
      ['قل', 'هو'],
    ]);
    c.skipWord();
    expect(c.cursor.value, 1);
    c.skipWord();
    expect(c.cursor.value, 1, reason: 'آخر كلمة ما ليها تخطي');
  });
}
