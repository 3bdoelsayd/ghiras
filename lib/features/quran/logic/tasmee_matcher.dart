/// منطق مقارنة كلام القارئ بنص الآيات بدقة عالية ودعم التسميع كلمة بكلمة.

/// إزالة التشكيل ورسم عثماني وتوحيد الأحرف العربية للتعرف الصوتي.
String normalizeArabic(String input) {
  var s = input
      .replaceAll(RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u08D3-\u08FF]'), '')
      .replaceAll(RegExp('[إأآٱ\u0671]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي')
      .replaceAll('ء', '');

  // توحيد الاختلافات الشائعة بين الكتابة العثمانية والإملاء القياسي للتعرف الصوتي
  s = s
      .replaceAll('باسم', 'بسم')
      .replaceAll('الرحمان', 'الرحمن')
      .replaceAll('صلوة', 'صلاة')
      .replaceAll('زكوة', 'زكاة')
      .replaceAll('سراط', 'صراط')
      .replaceAll('هاذا', 'هذا')
      .replaceAll('ذالك', 'ذلك');

  s = s.replaceAll(RegExp('[^\u0621-\u064A\\s]'), ' ');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

int _levenshtein(String a, String b) {
  final m = a.length, n = b.length;
  var prev = List<int>.generate(n + 1, (j) => j);
  for (var i = 1; i <= m; i++) {
    final cur = List<int>.filled(n + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= n; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      var v = prev[j] + 1;
      if (cur[j - 1] + 1 < v) v = cur[j - 1] + 1;
      if (prev[j - 1] + cost < v) v = prev[j - 1] + cost;
      cur[j] = v;
    }
    prev = cur;
  }
  return prev[n];
}

/// مطابقة مرنة بين الكلمة المسموعة والكلمة المتوقعة، مع تشخيص الخطأ.
(bool matched, String? errorType, String? errorHint) wordsSimilarWithDiagnosis(
  String heard,
  String expected, {
  double threshold = 0.65,
}) {
  if (heard == expected) return (true, null, null);

  final hNorm = normalizeArabic(heard);
  final eNorm = normalizeArabic(expected);
  if (hNorm == eNorm) return (true, null, null);
  if (hNorm.isEmpty || eNorm.isEmpty) return (false, 'empty', null);

  // كشف أخطاء التشكيل والنطق الشائعة

  // 1. أخطاء المدود (مد زائد أو ناقص)
  if (_containsMaddError(hNorm, eNorm)) {
    if (hNorm.length > eNorm.length) {
      return (false, 'madd_long', 'المد طويل زيادة عن اللازم');
    } else {
      return (false, 'madd_short', 'المد قصير - احرص على إطالة الحرف');
    }
  }

  // 2. أخطاء الحروف المتشابهة (ض/ظ، س/ص، ت/ط، د/ذ، ح/هـ، ع/أ)
  final confusedPairs = {
    'ض': 'ظ', 'ظ': 'ض',
    'س': 'ص', 'ص': 'س',
    'ت': 'ط', 'ط': 'ت',
    'د': 'ذ', 'ذ': 'د',
    'ح': 'ه', 'ه': 'ح',
    'ع': 'ا', 'ا': 'ع',
  };

  for (var i = 0; i < hNorm.length && i < eNorm.length; i++) {
    if (hNorm[i] != eNorm[i]) {
      final wrongChar = hNorm[i];
      final correctChar = eNorm[i];
      if (confusedPairs[wrongChar] == correctChar) {
        return (false, 'makhraj', 'خطأ في مخرج الحرف: "$wrongChar" بدلاً من "$correctChar"');
      }
    }
  }

  // 3. مطابقة اللاحقات والسوابق للشواهد المركبة (مثل و، ف، ب، ل)
  if (hNorm.length >= 3 && eNorm.length >= 3) {
    if (hNorm.endsWith(eNorm) || eNorm.endsWith(hNorm)) {
      return (true, null, null);
    }
    if (hNorm.startsWith(eNorm) || eNorm.startsWith(hNorm)) {
      return (true, null, null);
    }
  }

  final longest = hNorm.length > eNorm.length ? hNorm.length : eNorm.length;
  if (longest == 0) return (false, 'empty', null);
  final dist = _levenshtein(hNorm, eNorm);

  if (longest <= 4 && dist <= 1) return (true, null, null);
  if (longest > 4 && dist <= 2) return (true, null, null);

  final similarity = 1 - dist / longest;
  if (similarity >= threshold) {
    return (true, null, null);
  }

  // إذا كان الخطأ كبير
  return (false, 'pronunciation', 'خطأ في نطق الكلمة');
}

/// تحقق من وجود خطأ في المدود
bool _containsMaddError(String heard, String expected) {
  // حروف المد: ا، و، ي
  final maddChars = {'ا', 'و', 'ي'};

  int heardMadd = 0;
  int expectedMadd = 0;

  for (var c in heard.split('')) {
    if (maddChars.contains(c)) heardMadd++;
  }

  for (var c in expected.split('')) {
    if (maddChars.contains(c)) expectedMadd++;
  }

  // فرق كبير في عدد حروف المد = خطأ في المد
  return (heardMadd - expectedMadd).abs() >= 2;
}

/// نسخة قديمة للتوافقية (بدون تشخيص)
bool wordsSimilar(String heard, String expected, {double threshold = 0.65}) {
  final result = wordsSimilarWithDiagnosis(heard, expected, threshold: threshold);
  return result.$1;
}

class TasmeeResult {
  /// عدد الكلمات المقروءة صح.
  final int done;

  /// ترتيب الكلمة الخطأ (إن وجد).
  final int? errorPos;

  /// الكلمة المسموعة الخاطئة.
  final String heard;

  /// نوع الخطأ (للملاحظات التصحيحية)
  final String? errorType;

  /// رسالة توضيحية عن الخطأ
  final String? errorHint;

  const TasmeeResult(
    this.done, {
    this.errorPos,
    this.heard = '',
    this.errorType,
    this.errorHint,
  });
}

/// تقييم التلاوة كلمة بكلمة في الوقت الفعلي، مع تشخيص أخطاء النطق.
TasmeeResult evaluateRecitation(
  List<String> expected,
  List<String> spokenWords, [
  List<String>? tentativeWords,
  bool isFinal = false,
]) {
  final strict = spokenWords;
  final tentative = tentativeWords ?? [];

  var p = 0;
  var j = 0;

  // 1. تقييم الكلمات المثبتة (strictWords)
  while (j < strict.length && p < expected.length) {
    final heardWord = strict[j];
    final expWord = expected[p];

    final diagnosis = wordsSimilarWithDiagnosis(heardWord, expWord);
    if (diagnosis.$1) {
      // مطابقة صحيحة
      p++;
      j++;
      continue;
    }

    // محاولة دمج كلمتين مسموعتين
    if (j + 1 < strict.length) {
      final combined = '${strict[j]}${strict[j + 1]}';
      final combinedDiagnosis = wordsSimilarWithDiagnosis(combined, expWord);
      if (combinedDiagnosis.$1) {
        p++;
        j += 2;
        continue;
      }
    }

    // محاولة مطابقة كلمة مسموعة مع كلمتين متوقعتين
    if (p + 1 < expected.length) {
      final expectedCombined = '$expWord${expected[p + 1]}';
      final splitDiagnosis = wordsSimilarWithDiagnosis(heardWord, expectedCombined);
      if (splitDiagnosis.$1) {
        p += 2;
        j++;
        continue;
      }
    }

    final isLastStrict = (j == strict.length - 1);
    if (tentative.isNotEmpty || (!isFinal && isLastStrict)) {
      final hNorm = normalizeArabic(heardWord);
      final eNorm = normalizeArabic(expWord);
      if (eNorm.startsWith(hNorm) || hNorm.length < 2) {
        break;
      }
    }

    // خطأ مع تشخيص
    return TasmeeResult(
      p,
      errorPos: p,
      heard: heardWord,
      errorType: diagnosis.$2,
      errorHint: diagnosis.$3,
    );
  }

  // 2. تقييم الكلمات المؤقتة (tentativeWords) إن وجدت
  var tj = 0;
  while (tj < tentative.length && p < expected.length) {
    final heardWord = tentative[tj];
    final expWord = expected[p];

    if (wordsSimilar(heardWord, expWord)) {
      p++;
      tj++;
      continue;
    }

    if (tj + 1 < tentative.length &&
        wordsSimilar('${tentative[tj]}${tentative[tj + 1]}', expWord)) {
      p++;
      tj += 2;
      continue;
    }

    if (p + 1 < expected.length &&
        wordsSimilar(heardWord, '$expWord${expected[p + 1]}')) {
      p += 2;
      tj++;
      continue;
    }

    break;
  }

  return TasmeeResult(p);
}
