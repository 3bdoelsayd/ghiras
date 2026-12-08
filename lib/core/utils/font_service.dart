import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// خطوط صفحات المصحف (QCF) متضمّنة في التطبيق نفسه: assets/fonts/v2woff/p1..p604
/// ومعلنة في pubspec كعائلات QCF_P001..QCF_P604. يعني الصفحة بتترسم من غير أي
/// نت، والكلام اللي في قاعدة البيانات (رموز QPC v2) بيتحل بالخط المتضمّن ده.
///
/// التحميل من الشبكة كان بيدي أخطاء في اللوج على كل صفحة (المصدر رجع 404)،
/// ومكانش بيفيد حاجة لأن الخط موجود أصلاً. بقى مقفول، وسبناه متاح كخيار لصفحة
/// مش متضمّنة بس — عشان صفحة القرآن ما تتعلّقش بوجود اتصال.
class FontService {
  /// آخر صفحة متضمّنة كخط جوه التطبيق.
  static const int bundledPageCount = 604;

  /// تحميل خط صفحة من النت. مقفول: كل خطوط الصفحات مع التطبيق.
  static const bool allowNetworkDownload = false;

  static const String _baseUrl = 'https://static-cdn.tarteel.ai/qul/fonts';

  static final Set<String> _loadedFonts = {};

  static bool isBundledPage(int pageNumber) =>
      pageNumber >= 1 && pageNumber <= bundledPageCount;

  static String familyFor(int pageNumber) =>
      'QCF_P${pageNumber.toString().padLeft(3, '0')}';

  /// مفيش حاجة تتعمل للصفحات المتضمّنة: العائلة معلنة في pubspec والـ Flutter
  /// بيرسم بيها على طول. بنحمّل بس لو الصفحة مش متضمّنة والتحميل مسموح.
  static Future<void> loadPageFont(int pageNumber) async {
    if (isBundledPage(pageNumber)) return;
    if (!allowNetworkDownload) return;

    final fontName = familyFor(pageNumber);
    if (_loadedFonts.contains(fontName)) return;

    try {
      final directory = await getApplicationDocumentsDirectory();
      final fontDir = Directory('${directory.path}/fonts');
      if (!await fontDir.exists()) await fontDir.create(recursive: true);

      final filePath = '${fontDir.path}/p$pageNumber.ttf';
      final file = File(filePath);

      if (!await file.exists()) {
        await _downloadFont(pageNumber, filePath);
      }

      if (await file.exists()) {
        final fontData = await file.readAsBytes();
        final fontLoader = FontLoader(fontName);
        fontLoader.addFont(Future.value(ByteData.view(fontData.buffer)));
        await fontLoader.load();
        _loadedFonts.add(fontName);
        debugPrint('✅ Loaded font dynamically: $fontName');
      }
    } catch (e) {
      debugPrint('❌ Error loading font $fontName: $e');
    }
  }

  static Future<void> _downloadFont(int pageNumber, String savePath) async {
    try {
      final dio = Dio();
      final url = '$_baseUrl/p$pageNumber.ttf';
      await dio.download(url, savePath);
      debugPrint('📥 Downloaded font: p$pageNumber');
    } catch (e) {
      debugPrint('⚠️ Download failed for font p$pageNumber: $e');
    }
  }

  /// الصفحة الحالية واللي حواليها بتترسم من الخط المتضمّن، فمفيش تحميل مسبق.
  static Future<void> preloadFonts(int currentPage) async {
    if (isBundledPage(currentPage)) return;
    await loadPageFont(currentPage);
    for (int i = 1; i <= 3; i++) {
      if (currentPage + i <= bundledPageCount) loadPageFont(currentPage + i);
      if (currentPage - i >= 1) loadPageFont(currentPage - i);
    }
  }
}
