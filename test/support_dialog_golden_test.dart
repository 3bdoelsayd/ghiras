import 'package:flutter/foundation.dart'
    show TargetPlatform, debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ghiras/shared/widgets/support_dialog.dart';

/// لقطة من شاشة الدعم: فودافون كاش وانستا باي، وصف التقييم بيختفي على iOS.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    cairo.addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
    await cairo.load();
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(GetMaterialApp(
      debugShowCheckedModeBanner: false,
      // في التطبيق الخط الافتراضي هو خط النظام العربي؛ في الاختبار بنحمّل
      // Cairo بدله عشان اللقطة تبان زي الشاشة.
      theme: ThemeData(fontFamily: 'Cairo'),
      home: const Scaffold(
        backgroundColor: Color(0xFFEDE7DA),
        body: Center(child: SizedBox(width: 340, child: SupportDialog())),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('أندرويد: التقييم وفودافون كاش وانستا باي', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await pump(tester);
    expect(find.text('انستا باي'), findsOneWidget);
    expect(find.text('abdoelsaydelsherbiny@instapay'), findsOneWidget);
    expect(find.text('تقييم التطبيق'), findsOneWidget);
    await expectLater(find.byType(SupportDialog),
        matchesGoldenFile('goldens/support_dialog_android.png'));
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('iOS: مفيش صف تقييم لحد ما يبقى فيه App Store', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await pump(tester);
    expect(find.text('انستا باي'), findsOneWidget);
    expect(find.text('تقييم التطبيق'), findsNothing);
    await expectLater(find.byType(SupportDialog),
        matchesGoldenFile('goldens/support_dialog_ios.png'));
    debugDefaultTargetPlatformOverride = null;
  });
}
