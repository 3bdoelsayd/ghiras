import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/core/utils/font_service.dart';

/// صفحات المصحف بتترسم بخطوط متضمّنة في التطبيق (QCF_Pxxx). الاختبارات دي
/// بتتأكد إن مفيش صفحة محتاجة نت عشان تتكشف.
void main() {
  test('كل خطوط الصفحات موجودة ومعلنة في pubspec', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final files = Directory('assets/fonts/v2woff')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.ttf'))
        .toList();

    expect(files.length, FontService.bundledPageCount);

    for (final page in [1, 2, 601, 602, 604]) {
      final family = FontService.familyFor(page);
      expect(pubspec.contains('family: $family'), isTrue, reason: family);
      expect(File('assets/fonts/v2woff/p$page.ttf').existsSync(), isTrue,
          reason: 'p$page');
    }
  });

  test('مفيش تحميل من الشبكة لصفحة متضمّنة', () async {
    expect(FontService.allowNetworkDownload, isFalse);
    expect(FontService.isBundledPage(1), isTrue);
    expect(FontService.isBundledPage(601), isTrue);
    expect(FontService.isBundledPage(0), isFalse);
    expect(FontService.isBundledPage(FontService.bundledPageCount + 1), isFalse);

    // لو حاولت تنزّل، هتحتاج path_provider وترمي في الاختبار.
    await FontService.preloadFonts(601);
    await FontService.loadPageFont(601);
  });
}
