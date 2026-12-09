import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ghiras/features/reminders/views/zekr_reminders_screen.dart';
import 'package:hive/hive.dart';

/// الشاشة بتقرا الإعدادات من صندوق Hive، فالاختبار بيفتح صندوق مؤقت.
void main() {
  late Box<dynamic> settingsBox;

  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('ghiras_zekr_screen');
    Hive.init(dir.path);
    settingsBox = await Hive.openBox('settings');
  });

  setUp(() async {
    await settingsBox.clear();
    Get.reset();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: ZekrRemindersScreen()));
    await tester.pumpAndSettle();
  }

  /// بيفتح الشاشة بإعدادات محفوظة، من غير ما يلمس حاجة.
  ///
  /// الكتابة في Hive محتاجة timers حقيقية، فالاختبار بيكتب بره الزمن الوهمي.
  Future<void> pumpWithTimes(WidgetTester tester, List<int> times) async {
    await tester.runAsync(() async {
      await settingsBox.put('zekrReminderEnabled', true);
      await settingsBox.put('zekrReminderTimes', times);
      await settingsBox.put('zekrReminderTimesPerDay', times.length);
    });
    await pumpScreen(tester);
  }

  testWidgets('الشاشة بتفتح والتذكير شغّال من أول مرة', (tester) async {
    await pumpScreen(tester);

    expect(find.text('تذكير الذكر'), findsOneWidget);
    expect(find.text('تذكير بالصلاة على النبي والتسبيح'), findsOneWidget);
    // مفعّل افتراضيًا: المواعيد ظاهرة من غير ما المستخدم يفتح إعدادات.
    expect(find.text('عدد المرات في اليوم'), findsOneWidget);
    expect(find.text('مواعيد اليوم'), findsOneWidget);
    expect(find.text('اضغط لتغيير الوقت'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('لو المستخدم قفّله بنفسه، الشاشة بتفتح مقفولة', (tester) async {
    await tester.runAsync(() async {
      await settingsBox.put('zekrReminderEnabled', false);
    });
    await pumpScreen(tester);

    expect(find.text('عدد المرات في اليوم'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('بعد التفعيل: ٣ مواعيد، كل واحد ليه وقته', (tester) async {
    await pumpWithTimes(tester, <int>[8 * 60, 15 * 60, 22 * 60]);

    expect(find.text('عدد المرات في اليوم'), findsOneWidget);
    expect(find.text('مواعيد اليوم'), findsOneWidget);
    // ٨ و ١٠ بيظهروا كمان في اختيار الفترة فوق، ٣ العصر في المواعيد بس
    expect(find.text('٠٨:٠٠ ص'), findsNWidgets(2));
    expect(find.text('٠٣:٠٠ م'), findsOneWidget);
    expect(find.text('١٠:٠٠ م'), findsNWidgets(2));
    expect(find.text('اضغط لتغيير الوقت'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('المواعيد المحفوظة هي اللي بتظهر، مش توزيع افتراضي', (tester) async {
    await pumpWithTimes(tester, <int>[6 * 60, 12 * 60, 18 * 60, 23 * 60]);

    expect(find.text('اضغط لتغيير الوقت'), findsNWidgets(4));
    expect(find.text('٠٦:٠٠ ص'), findsOneWidget);
    expect(find.text('١٢:٠٠ م'), findsOneWidget);
    expect(find.text('٠٦:٠٠ م'), findsOneWidget);
    expect(find.text('١١:٠٠ م'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('الضغط على موعد بيفتح اختيار الوقت', (tester) async {
    await pumpWithTimes(tester, <int>[8 * 60, 15 * 60, 22 * 60]);

    await tester.tap(find.text('٠٣:٠٠ م'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsOneWidget);

    // بنقفل من غير ما نختار وقت، فالمواعيد بتفضل زي ما هي
    await tester.tap(find.byType(TextButton).first);
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(find.text('اضغط لتغيير الوقت'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });
}
