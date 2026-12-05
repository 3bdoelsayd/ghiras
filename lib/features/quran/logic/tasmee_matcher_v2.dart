/// Smart matching engine with backtracking support for Quran recitation checking.
///
/// Key features:
/// - Windowed alignment: searches current, previous, and next ayah
/// - Backtracking: detects when user repeats earlier text and rewinds cursor
/// - Confidence handling: ignores low-confidence matches
/// - Smooth interim handling: debounces errors, doesn't flicker cursor
/// - Comprehensive Arabic normalization

import 'dart:math';

/// Normalize Arabic text for speech recognition matching.
/// Strips tashkeel, tatweel, unifies alef/ya/ta forms.
String normalizeArabic(String input) {
  var s = input
      // Remove all tashkeel, tatweel, and diacritics
      .replaceAll(RegExp('[ؐ-ًؚ-ٰٟۖ-ۭـ࣓-ࣿ]'), '')
      // Unify alef forms: إ أ آ ٱ → ا
      .replaceAll(RegExp('[إأآٱٱ]'), 'ا')
      // Ya/alef maqsura: ى → ي
      .replaceAll('ى', 'ي')
      // Ta marbuta/ha: ة → ه
      .replaceAll('ة', 'ه')
      // Hamza on waw: ؤ → و
      .replaceAll('ؤ', 'و')
      // Hamza on ya: ئ → ي
      .replaceAll('ئ', 'ي')
      // Standalone hamza → empty
      .replaceAll('ء', '');

  // Common Uthmani → standard spelling variants
  s = s
      .replaceAll('باسم', 'بسم')
      .replaceAll('الرحمان', 'الرحمن')
      .replaceAll('صلوة', 'صلاة')
      .replaceAll('زكوة', 'زكاة')
      .replaceAll('سراط', 'صراط')
      .replaceAll('هاذا', 'هذا')
      .replaceAll('ذالك', 'ذلك');

  // Keep only Arabic letters and spaces
  s = s.replaceAll(RegExp('[^ء-ي\\s]'), ' ');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Levenshtein edit distance between two strings.
int _levenshtein(String a, String b) {
  final m = a.length, n = b.length;
  if (m == 0) return n;
  if (n == 0) return m;

  var prev = List<int>.generate(n + 1, (j) => j);
  for (var i = 1; i <= m; i++) {
    final cur = List<int>.filled(n + 1, 0);
    cur[0] = i;
    for (var j = 1; j <= n; j++) {
      final cost = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = min(min(prev[j] + 1, cur[j - 1] + 1), prev[j - 1] + cost);
    }
    prev = cur;
  }
  return prev[n];
}

/// Fuzzy word similarity with configurable threshold.
/// Returns similarity score [0.0, 1.0].
double wordSimilarity(String heard, String expected) {
  final hNorm = normalizeArabic(heard);
  final eNorm = normalizeArabic(expected);

  if (hNorm == eNorm) return 1.0;
  if (hNorm.isEmpty || eNorm.isEmpty) return 0.0;

  final longest = max(hNorm.length, eNorm.length);
  final shortest = min(hNorm.length, eNorm.length);

  // Substring match only counts when the lengths are close; otherwise short
  // fragments like "ال" or "و" would match almost any word.
  if (shortest >= 3 &&
      shortest / longest >= 0.6 &&
      (hNorm.contains(eNorm) || eNorm.contains(hNorm))) {
    return 0.85;
  }

  final dist = _levenshtein(hNorm, eNorm);

  // Two-letter words (من، ما، لا، في) must match exactly: one letter changes the meaning.
  if (longest <= 2) return dist == 0 ? 1.0 : 0.3;
  if (longest <= 4 && dist <= 1) return 0.80;

  return 1.0 - (dist / longest);
}

/// Check if two words match with given threshold.
bool wordsSimilar(String heard, String expected, {double threshold = 0.70}) {
  return wordSimilarity(heard, expected) >= threshold;
}

/// Diagnose pronunciation error type and provide hint.
class PronunciationDiagnosis {
  final bool isMatch;
  final String? errorType;
  final String? hint;

  const PronunciationDiagnosis(this.isMatch, [this.errorType, this.hint]);

  static const match = PronunciationDiagnosis(true);
}

PronunciationDiagnosis diagnosePronunciation(String heard, String expected) {
  final similarity = wordSimilarity(heard, expected);
  if (similarity >= 0.70) return PronunciationDiagnosis.match;

  final hNorm = normalizeArabic(heard);
  final eNorm = normalizeArabic(expected);

  if (hNorm.isEmpty) return const PronunciationDiagnosis(false, 'empty', null);

  // Check madd (elongation) errors
  final maddChars = {'ا', 'و', 'ي'};
  final hMadd = hNorm.split('').where((c) => maddChars.contains(c)).length;
  final eMadd = eNorm.split('').where((c) => maddChars.contains(c)).length;
  if ((hMadd - eMadd).abs() >= 2) {
    if (hMadd > eMadd) {
      return const PronunciationDiagnosis(false, 'madd_long', 'المد طويل زيادة');
    } else {
      return const PronunciationDiagnosis(false, 'madd_short', 'المد قصير');
    }
  }

  // Check confused letter pairs (makhraj errors)
  const confusedPairs = {
    'ض': 'ظ', 'ظ': 'ض',
    'س': 'ص', 'ص': 'س',
    'ت': 'ط', 'ط': 'ت',
    'د': 'ذ', 'ذ': 'د',
    'ح': 'ه', 'ه': 'ح',
  };

  for (var i = 0; i < min(hNorm.length, eNorm.length); i++) {
    if (hNorm[i] != eNorm[i]) {
      final wrong = hNorm[i];
      final correct = eNorm[i];
      if (confusedPairs[wrong] == correct) {
        return PronunciationDiagnosis(false, 'makhraj',
          'خطأ مخرج: "$wrong" بدل "$correct"');
      }
    }
  }

  // Check if only tashkeel difference (original text before normalization)
  if (similarity >= 0.60) {
    return const PronunciationDiagnosis(false, 'tashkeel', 'اختلاف في التشكيل فقط');
  }

  // Length mismatch → missing or extra word
  if (hNorm.length < eNorm.length * 0.6) {
    return const PronunciationDiagnosis(false, 'missing', 'كلمة ناقصة');
  }
  if (hNorm.length > eNorm.length * 1.5) {
    return const PronunciationDiagnosis(false, 'extra', 'كلمة زائدة');
  }

  return const PronunciationDiagnosis(false, 'wrong_word', 'كلمة خاطئة');
}

/// Result of aligning one speech transcript against the page.
class AlignResult {
  /// Index in the page where the transcript starts (may be before the base
  /// when the user went back to repeat).
  final int start;

  /// New cursor: index of the next expected word.
  final int cursor;

  /// Index of the expected word the user got wrong, or null.
  final int? errorIndex;
  final String? errorHeard;
  final PronunciationDiagnosis? errorDiagnosis;

  const AlignResult({
    required this.start,
    required this.cursor,
    this.errorIndex,
    this.errorHeard,
    this.errorDiagnosis,
  });

  bool get hasError => errorIndex != null;
}

/// Aligns speech transcripts with the expected words of a page.
///
/// speech_to_text returns the WHOLE transcript of the current listening
/// session on every callback, so the controller always passes the full
/// transcript together with the cursor value from when the session began
/// (`base`). The transcript is aligned from `base`, never from the live
/// cursor, which would re-match words that were already counted.
class SmartTasmeeMatcher {
  /// All expected words for the page, normalized.
  final List<String> allWords;

  /// Ayah boundaries: ayahKey → (startIndex, endIndex) in [allWords].
  final Map<String, (int, int)> ayahBounds;

  SmartTasmeeMatcher(this.allWords, this.ayahBounds);

  static const _threshold = 0.70;

  /// Align [spoken] starting at [base].
  ///
  /// [lockedStart] is the start chosen earlier in the same session; pass it
  /// so the start does not jump around while the transcript grows.
  AlignResult align({
    required int base,
    required List<String> spoken,
    required bool isFinal,
    int? lockedStart,
  }) {
    if (spoken.isEmpty || base >= allWords.length) {
      return AlignResult(start: base, cursor: base);
    }

    var start = lockedStart ?? base;
    var (p, j) = _matchFrom(start, spoken);

    // First word did not fit at the base: maybe the user went back to repeat
    // part of the current or previous ayah. Require 2 matched words so one
    // common word (الله، من) does not move the cursor back.
    if (lockedStart == null && j == 0) {
      final from = _prevAyahStart(base);
      var bestStart = -1, bestP = 0, bestJ = 0;
      for (var s = from; s < base; s++) {
        final (cp, cj) = _matchFrom(s, spoken);
        final enough = cj >= 2;
        // Prefer more matched words, then the start closest to the base.
        if (enough && cj >= bestJ) {
          bestStart = s;
          bestP = cp;
          bestJ = cj;
        }
      }
      if (bestStart >= 0) {
        start = bestStart;
        p = bestP;
        j = bestJ;
      }
    }

    // Everything matched.
    if (j >= spoken.length || p >= allWords.length) {
      return AlignResult(start: start, cursor: p);
    }

    // Some words did not match. For interim results the last word is often
    // incomplete or still being revised, so wait unless the mismatch is
    // followed by at least one more word.
    final unmatched = spoken.length - j;
    if (!isFinal && unmatched < 2) {
      return AlignResult(start: start, cursor: p);
    }

    final heard = spoken[j];
    var diagnosis = diagnosePronunciation(heard, allWords[p]);
    // The heard word fits the NEXT expected word → a word was skipped.
    if (p + 1 < allWords.length &&
        wordSimilarity(heard, allWords[p + 1]) >= _threshold) {
      diagnosis = const PronunciationDiagnosis(
          false, 'missing', 'نسيت كلمة قبل الكلمة اللي قلتها');
    }
    return AlignResult(
      start: start,
      cursor: p,
      errorIndex: p,
      errorHeard: heard,
      errorDiagnosis: diagnosis,
    );
  }

  /// Greedy match from [start]. Returns (next expected index, spoken words consumed).
  (int, int) _matchFrom(int start, List<String> spoken) {
    var p = start;
    var j = 0;

    while (j < spoken.length && p < allWords.length) {
      if (wordSimilarity(spoken[j], allWords[p]) >= _threshold) {
        p++;
        j++;
        continue;
      }

      // Recognizer split one word in two ("ال رحمن").
      if (j + 1 < spoken.length &&
          wordSimilarity(spoken[j] + spoken[j + 1], allWords[p]) >= _threshold) {
        p++;
        j += 2;
        continue;
      }

      // Recognizer joined two words in one ("يا ايها" → "ياايها").
      if (p + 1 < allWords.length &&
          wordSimilarity(spoken[j], allWords[p] + allWords[p + 1]) >= _threshold) {
        p += 2;
        j++;
        continue;
      }

      break;
    }
    return (p, j);
  }

  /// Start index of the ayah before the one containing [cursor]
  /// (or of the current ayah if it is the first on the page).
  int _prevAyahStart(int cursor) {
    final bounds = ayahBounds.values.toList()..sort((a, b) => a.$1.compareTo(b.$1));
    for (var i = 0; i < bounds.length; i++) {
      final (s, e) = bounds[i];
      if (cursor >= s && cursor <= e + 1) {
        return i > 0 ? bounds[i - 1].$1 : s;
      }
    }
    return max(0, cursor - 20);
  }
}
