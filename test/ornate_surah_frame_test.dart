// الإطار المرسوم: ألا ينكسر في المقاسات الضيقة ولا مع أطول اسم سورة.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/widgets/ornate_surah_frame.dart';

Widget _wrap(Widget child, {double width = 320}) => MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: Center(child: SizedBox(width: width, child: child)),
        ),
      ),
    );

void main() {
  for (final size in [24.0, 48.0]) {
    testWidgets('renders at $size without overflow (longest surah name)',
        (tester) async {
      await tester.pumpWidget(_wrap(OrnateSurahFrame(
        name: 'المجادلة',
        isDark: false,
        height: size,
        fontSize: size == 48 ? 18 : 11,
        label: size == 48 ? 'سُورَةُ ' : '',
        expand: size == 48,
      )));
      expect(tester.takeException(), isNull);
      expect(find.textContaining('المجادلة'), findsOneWidget);
    });
  }

  testWidgets('dark variant renders', (tester) async {
    await tester.pumpWidget(_wrap(OrnateSurahFrame(
      name: 'البقرة',
      isDark: true,
      height: 24,
      fontSize: 11,
    )));
    expect(tester.takeException(), isNull);
  });
}
