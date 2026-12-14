import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:ghiras/features/statistics/statistics_screen.dart';

Widget wrap(Widget child) => ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (context, _) => MaterialApp(home: child),
    );

/// الشاشة بتقرا من Hive: ختمات (readPages) وآيات معلّم عليها.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('stats').path);
    await Hive.openBox('settings');
    final khatmah = await Hive.openBox('khatmah_box');
    await khatmah.put('khatmat_list', <Map<String, dynamic>>[
      {
        'id': 'a',
        'title': 'ختمة الشهر',
        'startDate': DateTime(2026, 12, 1).toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': 10,
        'readPages': <int>[1, 2, 3, 4, 5, 6, 7, 8, 9, 10],
      },
      {
        'id': 'b',
        'title': 'ختمة خلصت',
        'startDate': DateTime(2026, 1, 1).toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': 604,
        'readPages': <int>[for (var p = 1; p <= 604; p++) p],
      },
    ]);
    await Hive.box('settings').put('ayah_bookmarks', <Map<String, dynamic>>[
      {'surah': 1, 'ayah': 1},
      {'surah': 2, 'ayah': 255},
    ]);
  });

  testWidgets('الأرقام جاية من البيانات المحفوظة', (tester) async {
    await tester.pumpWidget(wrap(const StatisticsScreen()));
    // الشاشة بتقرا Hive بشكل غير متزامن.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    // مجموع الصفحات = ١٠ (الختمة الجارية) + ٦٠٤ (الختمة اللي خلصت).
    expect(find.text('614'), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // ختمة مكتملة
    expect(find.text('30'), findsOneWidget); // ٣٠ ورد في الختمة اللي خلصت
    expect(find.text('2'), findsOneWidget); // آيتين معلّم عليهم
    // ١٠ من ٦٠٤ = ٢٪
    expect(find.text('2%'), findsOneWidget);
  });

  testWidgets('مفيش بطاقات لأرقام مش محفوظة', (tester) async {
    await tester.pumpWidget(wrap(const StatisticsScreen()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    // التسميع والاستماع والسلاسل مفيش لها تخزين، فما ينفعش تظهر.
    expect(find.textContaining('تسميع'), findsNothing);
    expect(find.textContaining('استماع'), findsNothing);
    expect(find.textContaining('السلسلة'), findsNothing);
  });

  testWidgets('الختمة اللي لسه ما اتقراتش بتظهر كختمة جارية', (tester) async {
    // الكتابة على Hive لازم تكون جوه runAsync، وإلا الـfake async بيعلّق.
    await tester.runAsync(() => Hive.box('khatmah_box')
        .put('khatmat_list', <Map<String, dynamic>>[
      {
        'id': 'c',
        'title': 'ختمة جديدة',
        'startDate': DateTime(2026, 12, 1).toIso8601String(),
        'durationDays': 30,
        'initialPage': 1,
        'lastReadPage': 40,
        'readPages': <int>[],
      },
    ]));
    await tester.pumpWidget(wrap(const StatisticsScreen()));
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    expect(find.textContaining('مفيش ختمة جارية'), findsNothing);
    expect(find.textContaining('ختمة جديدة'), findsOneWidget);
    // آخر صفحة وقف عليها مش إنجاز: الصفر لسه صفر لحد ما يدوس «أتممت القراءة».
    expect(find.text('0%'), findsOneWidget);
  });
}
