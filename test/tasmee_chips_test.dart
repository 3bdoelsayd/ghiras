import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:ghiras/features/quran/widgets/tasmee_surah_chips.dart';

/// سبب الشاشة الحمرا اللي ظهرت على الجهاز: Obx بيرجع قبل ما يقرأ أي observable
/// فـ GetX بيرمي «improper use of a GetX». الاختبارات دي بتقفل الباب على
/// الرجوع لنفس الغلط في شرايط السور.
void main() {
  Widget host(Widget child) => MaterialApp(home: Scaffold(body: child));

  // الشاشة واحدة للصفحات كلها، فبناخد صفحة الفاتحة وصفحة 601 (فيها سورتين)
  // زي اللي ظهر فيهم الخطأ على الجهاز.
  for (final page in [1, 601]) {
    testWidgets('شرايط السور ما بتوقعش التطبيق والصفحة $page لسه بتتحمّل',
        (tester) async {
      // نفس حالة أول لحظة: loading = true ومفيش كلمات لسه.
      final tasmee = TasmeeController(page);
      expect(tasmee.loading.value, isTrue);
      expect(tasmee.words, isEmpty);

      await tester.pumpWidget(host(TasmeeSurahChips(tasmee: tasmee)));

      expect(tester.takeException(), isNull);
      expect(find.byType(ActionChip), findsNothing);
    });
  }

  testWidgets('لما الصفحة تخلص تحميل تبان شرايط السور', (tester) async {
    final tasmee = TasmeeController(1);
    await tester.pumpWidget(host(TasmeeSurahChips(tasmee: tasmee)));

    tasmee.words.add(TasmeeWord(1, 1, 1, false, 'بسم', text: 'بِسْمِ'));
    tasmee.loading.value = false;
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.byType(ActionChip), findsOneWidget);
    expect(find.text('الفاتحة'), findsOneWidget);
  });

  testWidgets('Obx اللي بيقرأ الـ observable الأول ما بيرميش، والقديم بيرمي',
      (tester) async {
    final tasmee = TasmeeController(1);

    // الشكل القديم (اللي كان في الشاشة): رجوع قبل أي قراءة.
    await tester.pumpWidget(host(Obx(() {
      if (tasmee.words.isEmpty) return const SizedBox.shrink();
      return Text('${tasmee.playingSurah.value}');
    })));
    expect(tester.takeException(), isNotNull,
        reason: 'ده اللي كان بيوقّع الشاشة على الجهاز');

    // الشكل الصح: قراءة الأول، وبعدين قرار العرض.
    await tester.pumpWidget(host(Obx(() {
      final playing = tasmee.playingSurah.value;
      if (tasmee.words.isEmpty) return const SizedBox.shrink();
      return Text('$playing');
    })));
    expect(tester.takeException(), isNull);
  });
}
