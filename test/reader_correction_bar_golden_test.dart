import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/widgets/reader_correction_bar.dart';

/// لقطة من شريط «قراءة مع التصحيح» عشان الشكل يتشاف بالعين مش بالكود بس.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final cairo = FontLoader('cairo');
    cairo.addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
    await cairo.load();
  });

  Widget harness(TasmeeController c) => GetMaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFFEDE7DA),
          body: Center(
            child: RepaintBoundary(
              child: SizedBox(
                width: 420,
                child: ReaderCorrectionBar(tasmee: c, onExit: () {}),
              ),
            ),
          ),
        ),
      );

  testWidgets('الشريط وهو بيسمع', (tester) async {
    final c = TasmeeController(1, revealAll: true, silent: true);
    c.loading.value = false;
    c.listening.value = true;
    c.message.value = 'جاري الاستماع... اقرأ الآن';
    await tester.pumpWidget(harness(c));
    await tester.pump();
    await expectLater(
      find.byType(ReaderCorrectionBar),
      matchesGoldenFile('goldens/reader_bar_listening.png'),
    );
  });

  testWidgets('الشريط عند الخطأ', (tester) async {
    final c = TasmeeController(1, revealAll: true, silent: true);
    c.loading.value = false;
    c.listening.value = true;
    c.errorPos.value = 3;
    c.words.add(TasmeeWord(1, 2, 4, false, 'الرحمن', text: 'الرحمن')
      ..matchIndex = 3);
    c.message.value = 'لسه مش مظبوطة.\nالكلمة الصحيحة: "الرحمن"\n\nاقراها صح وكرّرها:';
    await tester.pumpWidget(harness(c));
    await tester.pump();
    await expectLater(
      find.byType(ReaderCorrectionBar),
      matchesGoldenFile('goldens/reader_bar_error.png'),
    );
  });
}
