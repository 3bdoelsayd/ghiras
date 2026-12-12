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
    expect(find.text('هيظهر تاني بس لما ينزل تحديث جديد'), findsOneWidget);
  });

  testWidgets('زرار تمام بيقفل الكارت', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showDialog<void>(
              context: context,
              barrierDismissible: false,
              builder: (_) => const WhatsNewCard(),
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
    await tester.pumpAndSettle();
    expect(find.byType(WhatsNewCard), findsNothing);
  });
}
