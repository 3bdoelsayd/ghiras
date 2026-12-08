import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/widgets/swipe_page_view.dart';

/// القلب بالسحب: القرار نفسه، والشاشة بتتقلب فعلاً، وما بترجعش قبل أول صفحة.
void main() {
  test('قرار القلب من مسافة السحب أو سرعته', () {
    expect(swipeTurn(-200, 0), 1, reason: 'سحب لليسار = اللي بعدها');
    expect(swipeTurn(200, 0), -1, reason: 'سحب لليمين = اللي قبلها');
    expect(swipeTurn(-40, 0), 0, reason: 'سحبة صغيرة ما بتقلبش');
    expect(swipeTurn(-10, -900), 1, reason: 'سحبة سريعة قصيرة بتقلب');
    expect(swipeTurn(10, 900), -1);
  });

  testWidgets('السحب بيقلب الصفحة، وما بترجعش قبل أول صفحة', (tester) async {
    final controller = PageController();
    var index = 0;

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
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
    ));
    expect(find.text('صفحة 0'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('صفحة 1'), findsOneWidget, reason: 'القلب لقدام ما اشتغلش');

    await tester.fling(find.byType(PageView), const Offset(400, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('صفحة 0'), findsOneWidget, reason: 'الرجوع ما اشتغلش');

    // مفيش صفحة قبل الأولى.
    await tester.fling(find.byType(PageView), const Offset(400, 0), 1200);
    await tester.pumpAndSettle();
    expect(find.text('صفحة 0'), findsOneWidget);
  });
}
