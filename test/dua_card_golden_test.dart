import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:ghiras/shared/widgets/dua_card.dart';

/// لقطة من كارت الدعاء: في الإعدادات، والنافذة اللي بتظهر لوحدها.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final cairo = FontLoader('Cairo');
    cairo.addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
    await cairo.load();
    // خط الأيقونات: من غير تحميله الأيقونة بتطلع مربع فاضي في اللقطة.
    final icons = FontLoader('MaterialIcons');
    icons.addFont(File(
            '/downloads/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
        .readAsBytes()
        .then((b) => ByteData.view(Uint8List.fromList(b).buffer)));
    await icons.load();
  });

  Widget harness(Widget child, {double width = 420}) => GetMaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: 'Cairo'),
        // التطبيق بيشتغل بالعربي، فالكارت بيتعرض من اليمين للشمال.
        locale: const Locale('ar'),
        builder: (context, child) => Directionality(
          textDirection: TextDirection.rtl,
          child: child!,
        ),
        home: Scaffold(
          backgroundColor: const Color(0xFFEDE7DA),
          body: Center(
            child: RepaintBoundary(
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      );

  testWidgets('الكارت في الإعدادات', (tester) async {
    await tester.pumpWidget(harness(const DuaCard()));
    await tester.pumpAndSettle();
    expect(find.text(DuaCard.text), findsOneWidget);
    await expectLater(find.byType(DuaCard),
        matchesGoldenFile('goldens/dua_card_settings.png'));
  });

  testWidgets('النافذة اللي بتظهر لوحدها فيها زرار إغلاق', (tester) async {
    await tester.pumpWidget(harness(const SizedBox.shrink()));
    await tester.pumpAndSettle();
    final ctx = tester.element(find.byType(Scaffold));
    DuaCard.show(ctx);
    await tester.pumpAndSettle();
    expect(find.text(DuaCard.text), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    await expectLater(find.byType(DuaCardDialog),
        matchesGoldenFile('goldens/dua_card_dialog.png'));
  });
}
