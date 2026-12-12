import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/features/onboarding/data/onboarding_content.dart';
import 'package:ghiras/features/onboarding/views/onboarding_screen.dart';

/// شاشات الترحيب: بتظهر مرة واحدة، فيها تخطي، ومؤشر صفحات، وآخر شاشة فيها
/// الدعاء وزرار المشاركة.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('onb_test').path);
    await Hive.openBox(OnboardingSeen.boxName);
  });

  setUp(() async {
    await Hive.box(OnboardingSeen.boxName).clear();
  });

  Future<void> pump(WidgetTester tester, {VoidCallback? onFinish}) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: OnboardingScreen(onFinish: onFinish),
    ));
    await tester.pump();
  }

  test('خمس شاشات كحد أقصى، وصورها موجودة وخفيفة', () {
    expect(onboardingPages.length, lessThanOrEqualTo(5));
    for (final page in onboardingPages) {
      if (page.image == null) continue;
      expect(page.image, startsWith('assets/onboarding/'));
      final file = File(page.image!);
      expect(file.existsSync(), isTrue, reason: page.image);
      // الصور WebP بجودة عالية (q92) ومقاسها كافي للشاشات الكبيرة،
      // فسقف الحجم اتوسّع مع طلب الجودة العالية.
      expect(file.lengthSync(), lessThan(400 * 1024), reason: page.image);
    }
    // الترتيب المتفق عليه: شاب بالمصحف، ست بالسبحة، عجوز بالراديو،
    // شاب بالتسميع، وبعدين الدعاء.
    expect(
      onboardingPages.map((OnboardingPage p) => p.image).toList(),
      <String>[
        'assets/onboarding/pose_young_phone_standing.webp',
        'assets/onboarding/pose_woman_phone_tasbeeh.webp',
        'assets/onboarding/pose_old_radio.webp',
        'assets/onboarding/pose_young_phone_tasmee.webp',
        'assets/onboarding/pose_all_dua.webp',
      ],
    );
    // شاشة الدعاء: صورة التلاتة مع بعض صغيرة، والنص بس.
    expect(onboardingPages.last.layout, OnboardingLayout.plain);
    expect(onboardingPages.last.image, 'assets/onboarding/pose_all_dua.webp');
  });

  testWidgets('أول شاشة بترحيب وزرار تخطي', (tester) async {
    await pump(tester);
    expect(find.text('أهلاً بك في غِراس'), findsOneWidget);
    expect(find.text('تخطي'), findsOneWidget);
    expect(find.text('1 / ${onboardingPages.length}'), findsOneWidget);
  });

  testWidgets('آخر شاشة فيها الدعاء وزرار المشاركة', (tester) async {
    await pump(tester);
    for (var i = 0; i < onboardingPages.length - 1; i++) {
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
    }
    expect(find.text('دعاء'), findsOneWidget);
    expect(find.text('شارك التطبيق مع أصحابك'), findsOneWidget);
    expect(find.text('ابدأ'), findsOneWidget);
    expect(find.text('تخطي'), findsNothing);
  });

  testWidgets('التخطي بينهي الشاشات وبيسجّل إنها اتشافت', (tester) async {
    var finished = 0;
    await pump(tester, onFinish: () => finished++);
    expect(OnboardingSeen.value, isFalse);
    await tester.tap(find.text('تخطي'));
    // الشاشة بتدوب ٢٤٠ مللي قبل ما تنادي onFinish.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(finished, 1);
    expect(OnboardingSeen.value, isTrue);
  });
}
