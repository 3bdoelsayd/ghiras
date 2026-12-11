import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/core/utils/launch_dialogs.dart';

void main() {
  test('نافذة الدعم كل ٥ فتحات', () {
    for (final n in [5, 15, 25]) {
      final d = LaunchDialogs.forOpen(openCount: n, pending: false);
      expect(d.support, isTrue, reason: 'فتحة $n');
      expect(d.dua, isFalse, reason: 'فتحة $n');
    }
  });

  test('كارت الدعاء كل ١٠ فتحات', () {
    for (final n in [10, 20, 30]) {
      final d = LaunchDialogs.forOpen(openCount: n, pending: false);
      expect(d.dua, isFalse, reason: 'الكارت بيتأجل لو الدعم مستحق');
      expect(d.duaPending, isTrue, reason: 'فتحة $n');
    }
  });

  test('لو الاتنين مستحقين: الدعم الأول والكارت في الفتحة اللي بعدها', () {
    final tenth = LaunchDialogs.forOpen(openCount: 10, pending: false);
    expect(tenth.support, isTrue);
    expect(tenth.dua, isFalse);
    expect(tenth.duaPending, isTrue);

    final eleventh = LaunchDialogs.forOpen(openCount: 11, pending: true);
    expect(eleventh.support, isFalse);
    expect(eleventh.dua, isTrue);
    expect(eleventh.duaPending, isFalse);
  });

  test('ما فيش فتحة بتظهر فيها الاتنين', () {
    for (var n = 1; n <= 60; n++) {
      final d = LaunchDialogs.forOpen(openCount: n, pending: false);
      expect(d.support && d.dua, isFalse, reason: 'فتحة $n');
    }
  });

  test('الكارت ما بيفضلش معلّق لو اتأجل مرة', () {
    var pending = false;
    var shown = 0;
    for (var n = 1; n <= 45; n++) {
      final d = LaunchDialogs.forOpen(openCount: n, pending: pending);
      pending = d.duaPending;
      if (d.dua) shown++;
    }
    // ١٠ و٢٠ و٣٠ و٤٠: أربع مرات، وكل واحد بيتأجل ويتعرض في الفتحة اللي بعدها.
    expect(shown, 4);
  });
}
