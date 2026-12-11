import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_judge.dart';

/// قاعدة التأكيد قبل الأحمر: كلمة بتتحمر بس لما تتعلّم في جزئين ورا بعض.
/// المستخدم (١١ ديسمبر): جزء واحد مش دليل، وإننا نفوّت غلطة صغيرة أفضل من
/// إننا نتهم قارئ صح.
void main() {
  test('كلمة متحمّرة في الجزء الأخير لوحدها مش حمرا', () {
    // الشوط خلص والكلمة اتعلّمت في الجزء الأخير بس: مفيش جزء بعده يأكدها،
    // فما تحمرش. قبل الإصلاح كان آخر جزء بيتخطى الشرط وبيحمّر على طول.
    final gate = FlagGate();
    expect(gate.confirm(3), isFalse,
        reason: 'جزء واحد في آخر الشوط مش كفاية');
  });

  test('كلمة متحمّرة في جزئين ورا بعض بتحمر', () {
    final gate = FlagGate();
    expect(gate.confirm(3), isFalse);
    expect(gate.confirm(3), isTrue);
  });

  test('كلمة مختلفة بتبدأ العدّ من جديد', () {
    final gate = FlagGate();
    expect(gate.confirm(3), isFalse);
    expect(gate.confirm(4), isFalse, reason: 'كلمة تانية مش تأكيد للأولى');
    expect(gate.confirm(4), isTrue);
  });

  test('شوط جديد بيصفّر التأكيد', () {
    final gate = FlagGate();
    expect(gate.confirm(3), isFalse);
    gate.reset();
    expect(gate.confirm(3), isFalse,
        reason: 'التأكيد ما يتورّثش من الشوط اللي فات');
    expect(gate.confirm(3), isTrue);
  });
}
