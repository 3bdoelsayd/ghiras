import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/widgets/swipe_page_view.dart';

/// القلب بالسحب: الاتجاه زي المصحف نفسه، والشاشة بتتقلب فعلاً، وما بترجعش قبل
/// أول صفحة.
void main() {
  test('قرار القلب في RTL: سحب لليمين = اللي بعدها', () {
    expect(swipeTurn(200, 0), 1, reason: 'سحب لليمين = اللي بعدها زي المصحف');
    expect(swipeTurn(-200, 0), -1, reason: 'سحب لليسار = اللي قبلها');
    expect(swipeTurn(40, 0), 0, reason: 'سحبة صغيرة ما بتقلبش');
    expect(swipeTurn(10, 900), 1, reason: 'سحبة سريعة قصيرة بتقلب لقدام');
    expect(swipeTurn(-10, -900), -1);
  });

  test('قرار القلب في LTR: الاتجاه بالعكس', () {
    expect(swipeTurn(-200, 0, rightToLeft: false), 1);
    expect(swipeTurn(200, 0, rightToLeft: false), -1);
    expect(swipeTurn(-10, -900, rightToLeft: false), 1);
  });

  // المرجع: الـ PageView العادية بتاعة Flutter في RTL — هي نفسها اللي شغالة في
  // شاشة المصحف. لو دي بتقلب لقدام بالسحب لليمين، يبقى التسميع لازم يقلب كده كمان.
  testWidgets('الـ PageView العادية في RTL بتقلب لقدام بالسحب لليمين',
      (tester) async {
    final controller = PageController();
    var index = 0;
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => PageView.builder(
              controller: controller,
              itemCount: 3,
              onPageChanged: (i) => setState(() => index = i),
              itemBuilder: (context, i) => Center(child: Text('صفحة $i')),
            ),
          ),
        ),
      ),
    ));
    expect(index, 0);

    await tester.fling(find.byType(PageView), const Offset(400, 0), 1200);
    await tester.pumpAndSettle();
    expect(index, 1, reason: 'المرجع: السحب لليمين في RTL بيقلب لقدام');
  });

  testWidgets('السحب بيقلب الصفحة زي المصحف، وما بترجعش قبل أول صفحة',
      (tester) async {
    final controller = PageController();
    var index = 0;

    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SwipePageView(
              controller: controller,
              currentIndex: index,
              itemCount: 3,
              onPageChanged: (i) => setState(() => index = i),
              itemBuilder: (context, i) => Center(child: Text('صفحة $i')),
            ),
          ),
        ),
      ),
    ));
    expect(find.text('صفحة 0'), findsOneWidget);

    // لقدام: سحب لليمين (نفس اتجاه المصحف).
    await tester.fling(find.byType(PageView), const Offset(400, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('صفحة 1'), findsOneWidget, reason: 'القلب لقدام ما اشتغلش');

    // لورا: سحب لليسار.
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('صفحة 0'), findsOneWidget, reason: 'الرجوع ما اشتغلش');

    // مفيش صفحة قبل الأولى.
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('صفحة 0'), findsOneWidget);
  });
}
