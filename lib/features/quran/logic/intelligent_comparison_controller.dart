import 'package:get/get.dart';
import '../data/reciters_data.dart';
import 'reciter_audio_controller.dart';

/// نظام المقارنة الذكي بين تلاوة المستخدم والقراء المرجعيين
class IntelligentComparisonController extends GetxController {
  final ReciterAudioController _audioController = Get.find();

  final comparisonEnabled = false.obs;
  final selectedReciter = Rxn<ReciterData>();
  final comparisonFeedback = ''.obs;
  final pronunciationScore = 0.0.obs; // 0.0 to 100.0
  final tajweedScore = 0.0.obs; // 0.0 to 100.0

  /// تفعيل/إيقاف المقارنة مع القارئ
  void toggleComparison(bool enabled) {
    comparisonEnabled.value = enabled;
    if (!enabled) {
      comparisonFeedback.value = '';
      pronunciationScore.value = 0.0;
      tajweedScore.value = 0.0;
    }
  }

  /// اختيار القارئ المرجعي
  void selectReciter(ReciterData reciter) {
    selectedReciter.value = reciter;
    _audioController.setReciter(reciter);
  }

  /// تشغيل الصوت المرجعي للآية الحالية
  Future<void> playReferenceAyah(int surah, int ayah) async {
    if (selectedReciter.value == null) {
      Get.snackbar(
        'تنبيه',
        'يرجى اختيار قارئ مرجعي أولاً',
        snackPosition: SnackPosition.BOTTOM,
      );
      return;
    }

    await _audioController.playAyah(surah, ayah);
  }

  /// مقارنة نطق المستخدم مع النطق المرجعي
  ///
  /// ملاحظة: هذه نسخة أساسية تعتمد على التحليل النصي فقط.
  /// للحصول على مقارنة صوتية حقيقية، يجب دمج:
  /// - Whisper AI لتحويل الصوت إلى نص مع phonemes
  /// - مقارنة الـ phonemes بين تسجيل المستخدم والقارئ
  /// - تحليل المدود والغنن والإدغام
  Future<void> compareWithReference({
    required String userRecitation,
    required String expectedText,
    required int surah,
    required int ayah,
  }) async {
    if (!comparisonEnabled.value || selectedReciter.value == null) {
      return;
    }

    // تحليل أساسي (يمكن تطويره لاحقاً)
    final feedback = _analyzeRecitation(userRecitation, expectedText);
    comparisonFeedback.value = feedback;

    // حساب الدرجة (تقريبي)
    final score = _calculateScore(userRecitation, expectedText);
    pronunciationScore.value = score;
    tajweedScore.value = score; // يمكن حسابها بشكل منفصل
  }

  String _analyzeRecitation(String user, String expected) {
    final userNorm = _normalizeForComparison(user);
    final expectedNorm = _normalizeForComparison(expected);

    if (userNorm == expectedNorm) {
      return '✅ ما شاء الله! النطق صحيح تماماً';
    }

    final feedback = StringBuffer();
    feedback.writeln('💡 ملاحظات التحسين:');

    // تحليل المدود
    if (_hasMaddError(user, expected)) {
      feedback.writeln('• انتبه لطول المدود');
    }

    // تحليل الحروف
    final wrongLetters = _findWrongLetters(user, expected);
    if (wrongLetters.isNotEmpty) {
      feedback.writeln('• تحقق من نطق الحروف: ${wrongLetters.join(", ")}');
    }

    if (feedback.length <= 25) {
      return 'جيد، لكن يمكنك التحسين';
    }

    return feedback.toString();
  }

  double _calculateScore(String user, String expected) {
    final userNorm = _normalizeForComparison(user);
    final expectedNorm = _normalizeForComparison(expected);

    if (userNorm == expectedNorm) return 100.0;

    // Levenshtein distance approximation
    final maxLen = expectedNorm.length;
    if (maxLen == 0) return 0.0;

    var matches = 0;
    for (var i = 0; i < userNorm.length && i < expectedNorm.length; i++) {
      if (userNorm[i] == expectedNorm[i]) matches++;
    }

    return (matches / maxLen * 100).clamp(0.0, 100.0);
  }

  String _normalizeForComparison(String text) {
    return text
        .replaceAll(RegExp(r'[ًٌٍَُِّْ]'), '') // إزالة التشكيل
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .trim();
  }

  bool _hasMaddError(String user, String expected) {
    final maddLetters = ['ا', 'و', 'ي', 'آ'];
    var userMaddCount = 0;
    var expectedMaddCount = 0;

    for (final letter in maddLetters) {
      userMaddCount += letter.allMatches(user).length;
      expectedMaddCount += letter.allMatches(expected).length;
    }

    return (userMaddCount - expectedMaddCount).abs() > 0;
  }

  List<String> _findWrongLetters(String user, String expected) {
    final wrong = <String>[];
    final userNorm = _normalizeForComparison(user);
    final expectedNorm = _normalizeForComparison(expected);

    for (var i = 0; i < userNorm.length && i < expectedNorm.length; i++) {
      if (userNorm[i] != expectedNorm[i]) {
        wrong.add('"${userNorm[i]}" ← "${expectedNorm[i]}"');
      }
    }

    return wrong.take(3).toList(); // أول 3 أخطاء فقط
  }

  /// إعادة تشغيل الآية للاستماع للنطق الصحيح
  Future<void> replayReference() async {
    if (_audioController.currentSurah.value > 0 &&
        _audioController.currentAyah.value > 0) {
      await _audioController.playAyah(
        _audioController.currentSurah.value,
        _audioController.currentAyah.value,
      );
    }
  }
}
