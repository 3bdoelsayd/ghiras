import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ghiras/features/reminders/views/zekr_reminders_screen.dart';
import 'package:hive/hive.dart';

/// الشاشة بتقرا الإعدادات من صندوق Hive، فالاختبار بيفتح صندوق مؤقت.
void main() {
  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('ghiras_zekr_screen');
    Hive.init(dir.path);
    await Hive.openBox('settings');
  });

  tearDownAll(() async {
    await Hive.close();
  });

  testWidgets('الشاشة بتفتح، والتذكير مقفول في الأول', (tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: ZekrRemindersScreen()));
    await tester.pumpAndSettle();

    expect(find.text('تذكير الذكر'), findsOneWidget);
    expect(find.text('تذكير بالصلاة على النبي والتسبيح'), findsOneWidget);
    expect(find.text('عدد المرات في اليوم'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
