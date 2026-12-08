import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:ghiras/features/quran/views/reciters_page.dart';

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = File(p).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _loadFont('Cairo', ['assets/fonts/Cairo-Regular.ttf', 'assets/fonts/Cairo-Bold.ttf']);
    await _loadFont('AmiriQuran', ['assets/fonts/AmiriQuran-Regular.ttf']);
    final dir = Directory.systemTemp.createTempSync('ghiras_hive');
    Hive.init(dir.path);
    await Hive.openBox('settings');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({
      'reciters-ar': jsonEncode([
        {
          'id': 1,
          'name': 'أحمد بن علي العجمي',
          'letter': 'أ',
          'moshaf': [
            {'id': 1, 'name': 'حفص عن عاصم - مرتل', 'server': 'https://server8.mp3quran.net/ajm/', 'surah_total': 114, 'moshaf_type': 0, 'surah_list': '1,2,3'}
          ]
        },
        {
          'id': 2,
          'name': 'محمود خليل الحصري',
          'letter': 'م',
          'moshaf': [
            {'id': 1, 'name': 'حفص عن عاصم - مرتل', 'server': 'https://server13.mp3quran.net/husr/', 'surah_total': 114, 'moshaf_type': 0, 'surah_list': '1,2,3'}
          ]
        },
        {
          'id': 3,
          'name': 'حمد الدريعي',
          'letter': 'ح',
          'moshaf': [
            {'id': 2, 'name': 'ورش عن نافع - مرتل', 'server': 'https://server1.mp3quran.net/dry/', 'surah_total': 114, 'moshaf_type': 0, 'surah_list': '1,2,3'}
          ]
        }
      ]),
      'moshaf-ar': jsonEncode({
        'riwayat': [
          {'id': 1, 'name': 'حفص عن عاصم'},
          {'id': 2, 'name': 'ورش عن نافع'}
        ]
      }),
      'suwar-ar': jsonEncode([
        {'id': 1, 'name': 'الفاتحة'},
        {'id': 2, 'name': 'البقرة'},
        {'id': 3, 'name': 'آل عمران'}
      ]),
    });
  });

  Future<void> pumpPage(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: ScreenUtilInit(
          designSize: const Size(375, 812),
          builder: (_, __) => const RecitersPage(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  const sizes = {
    'tablet_landscape': Size(1280, 800),
    'tablet_portrait': Size(800, 1280),
    'phone': Size(412, 915),
  };

  for (final entry in sizes.entries) {
    testWidgets('reciters layout ${entry.key}', (tester) async {
      await pumpPage(tester, entry.value);
      await expectLater(
        find.byType(RecitersPage),
        matchesGoldenFile('goldens/reciters_${entry.key}.png'),
      );
    });
  }
}
