import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/core/constants/app_info.dart';
import 'package:ghiras/features/updates/whats_new.dart';

/// كارت «الجديد في التحديث» بيظهر مرة واحدة لكل نسخة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Box box;
  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('whatsnew').path);
    box = await Hive.openBox('settings');
  });

  setUp(() async {
    await box.clear();
  });

  test('بيظهر أول مرة بعد تحديث، وما بيظهرش تاني', () async {
    expect(WhatsNew.isDue(box), isTrue);
    await WhatsNew.markSeen(box);
    expect(WhatsNew.isDue(box), isFalse);
  });

  test('لو النسخة المخزنة قديمة بيرجع يظهر', () async {
    await box.put(WhatsNew.storageKey, '1.9.0');
    expect(WhatsNew.isDue(box), isTrue);
  });

  test('النسخة اللي الكارت بيتكلم عنها هي نسخة التطبيق', () {
    expect(WhatsNew.version, AppInfo.version);
  });

  testWidgets('الكارت فيه الأربع سطور وزرار تمام', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: WhatsNewCard())));
    await tester.pump();

    expect(find.text('التحديث ده فيه حاجات جديدة ليك:'), findsOneWidget);
    for (final item in WhatsNew.items) {
      expect(find.text(item), findsOneWidget);
    }
    expect(find.text('تمام'), findsOneWidget);
  });

  testWidgets('زرار تمام بيعمل fade للكارت بدل ما يختفي فجأة', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    // بنفتح بنفس طريقة التطبيق (showGeneralDialog + fade ٢٢٠ مللي)، لأن
    // الحفظ في Hive مش بيشتغل جوه الـfake async بتاع اختبار الويدجت.
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showGeneralDialog<void>(
              context: context,
              barrierDismissible: false,
              barrierLabel: 'الجديد في التحديث',
              transitionDuration: const Duration(milliseconds: 220),
              pageBuilder: (_, __, ___) => const WhatsNewCard(),
              transitionBuilder: (_, animation, __, child) =>
                  FadeTransition(opacity: animation, child: child),
            ),
            child: const Text('افتح'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('افتح'));
    await tester.pumpAndSettle();
    expect(find.byType(WhatsNewCard), findsOneWidget);

    await tester.ensureVisible(find.text('تمام'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تمام'));
    // لسه موجود بعد ٨٠ مللي من الدوس: بيتلاشى مش بيختفي فجأة.
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byType(WhatsNewCard), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(WhatsNewCard), findsNothing);
  });
}
