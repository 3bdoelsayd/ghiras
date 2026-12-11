import 'dart:io';

import 'package:flutter/material.dart';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/views/full_player_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    // خط الأيقونات نفسه اللي التطبيق بيرسم بيه، عشان اللقطة تبان زي الجهاز.
    final icons = FontLoader('MaterialIcons')
      ..addFont(File('/downloads/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf')
          .readAsBytes()
          .then((List<int> b) => ByteData.view(Uint8List.fromList(b).buffer)));
    await icons.load();
    final cairo = FontLoader('Cairo');
    cairo.addFont(rootBundle.load('assets/fonts/Cairo-Regular.ttf'));
    await cairo.load();
  });

  testWidgets('player', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(fontFamily: 'Cairo'),
      home: PlayerView(
        title: 'سورة الملك',
        subtitle: 'محمود خليل الحصري',
        position: const Duration(minutes: 2, seconds: 35),
        total: const Duration(minutes: 5, seconds: 3),
        buffered: const Duration(minutes: 3, seconds: 20),
        playing: true,
        canPrevious: true,
        canNext: true,
        onPlayPause: () {},
        onSeek: (_) {},
        onPrevious: () {},
        onNext: () {},
        onSkip: (_) {},
        footer: const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'مؤقت النوم',
            style: TextStyle(fontFamily: 'Cairo', color: Colors.white60, fontSize: 13),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(PlayerView), matchesGoldenFile('goldens/player_full.png'));
  });
}
