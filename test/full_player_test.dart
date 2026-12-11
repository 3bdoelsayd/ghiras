import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/views/full_player_screen.dart';

/// شاشة التشغيل الكاملة: بتفتح من الشريط المصغر، وفيها اسم السورة والقارئ،
/// وشريط سحب، وأزرار تشغيل و١٠ ثواني وسابق/تالي.
void main() {
  Future<void> pump(WidgetTester tester, {
    required void Function() onPlay,
    required void Function(Duration) onSkip,
    required void Function() onPrev,
    required void Function() onNext,
    required void Function(Duration) onSeek,
    bool playing = true,
  }) async {
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: PlayerView(
        title: 'سورة الملك',
        subtitle: 'محمود خليل الحصري',
        position: const Duration(minutes: 2, seconds: 35),
        total: const Duration(minutes: 5, seconds: 3),
        playing: playing,
        canPrevious: true,
        canNext: true,
        onPlayPause: onPlay,
        onSkip: onSkip,
        onPrevious: onPrev,
        onNext: onNext,
        onSeek: onSeek,
      ),
    ));
    await tester.pump();
  }

  testWidgets('اسم السورة والقارئ ظاهرين', (tester) async {
    await pump(tester,
        onPlay: () {}, onSkip: (_) {}, onPrev: () {}, onNext: () {}, onSeek: (_) {});
    expect(find.text('سورة الملك'), findsWidgets);
    expect(find.text('محمود خليل الحصري'), findsOneWidget);
  });

  testWidgets('زرار التشغيل بينادي المشغل', (tester) async {
    var taps = 0;
    await pump(tester,
        onPlay: () => taps++, onSkip: (_) {}, onPrev: () {}, onNext: () {}, onSeek: (_) {});
    await tester.tap(find.byIcon(Icons.pause_rounded));
    expect(taps, 1);
  });

  testWidgets('تقديم وتأخير ١٠ ثواني', (tester) async {
    final List<Duration> skips = <Duration>[];
    await pump(tester,
        onPlay: () {}, onSkip: skips.add, onPrev: () {}, onNext: () {}, onSeek: (_) {});
    await tester.tap(find.byIcon(Icons.forward_10_rounded));
    await tester.tap(find.byIcon(Icons.replay_10_rounded));
    expect(skips, <Duration>[
      const Duration(seconds: 10),
      const Duration(seconds: -10),
    ]);
  });

  testWidgets('السابق والتالي بينادوا المشغل', (tester) async {
    var prev = 0;
    var next = 0;
    await pump(tester,
        onPlay: () {},
        onSkip: (_) {},
        onPrev: () => prev++,
        onNext: () => next++,
        onSeek: (_) {});
    await tester.tap(find.byIcon(Icons.skip_previous_rounded));
    await tester.tap(find.byIcon(Icons.skip_next_rounded));
    expect(prev, 1);
    expect(next, 1);
  });
}
