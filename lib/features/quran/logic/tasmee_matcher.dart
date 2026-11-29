/// منطق مقارنة كلام القارئ بنص الآيات (بدون أي اعتماد على Flutter عشان يتختبر بسهولة).

/// يشيل التشكيل وعلامات الوقف والتطويل ويوحّد الألف والياء والتاء المربوطة.
String normalizeArabic(String input) {
  var s = input
      .replaceAll(RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640\u08D3-\u08FF]'), '')
      .replaceAll(RegExp('[إأآٱ\u0671]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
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

/// تشابه مقبول بين كلمة مسموعة وكلمة متوقعة (حد 70%).
bool wordsSimilar(String heard, String expected, {double threshold = 0.7}) {
  if (heard == expected) return true;
  final longest = heard.length > expected.length ? heard.length : expected.length;
  if (longest == 0) return false;
  return 1 - _levenshtein(heard, expected) / longest >= threshold;
}

class TasmeeResult {
  /// عدد الكلمات الصح من بداية القائمة المتوقعة.
  final int done;

  /// ترتيب الكلمة الغلط في القائمة المتوقعة، أو null لو مفيش غلط.
  final int? errorPos;

  /// اللي سمعناه مكان الكلمة الغلط.
  final String heard;

  const TasmeeResult(this.done, {this.errorPos, this.heard = ''});
}

/// [expected]: الكلمات الصح (مطبّعة) بالترتيب.
/// [strictWords]: كلمات القارئ اللي اتثبتت (أي غلط فيها يتعلّم).
/// [tentativeWords]: آخر كلمات لسه ممكن تتغير (الغلط فيها بيتأجل).
///
/// محركات التعرف على الصوت بتقسّم الكلمات أو تدمجها (مثلاً "يا ايها" بدل "يَٰٓأَيُّهَا")،
/// فبنجرّب ندمج لحد 3 كلمات مسموعة، أو نطابق كلمة مسموعة بكلمتين متوقعتين.
TasmeeResult evaluateRecitation(
  List<String> expected,
  List<String> strictWords,
  List<String> tentativeWords,
) {
  var p = 0;

  // returns new j, or -1 for "stop without error", or -2 for "mistake".
  int step(List<String> h, int j) {
    final e = expected[p];
    if (wordsSimilar(h[j], e)) {
      p++;
      return j + 1;
    }
    for (var k = 2; k <= 3 && j + k <= h.length; k++) {
      if (wordsSimilar(h.sublist(j, j + k).join(), e)) {
        p++;
        return j + k;
      }
    }
    if (p + 1 < expected.length && wordsSimilar(h[j], e + expected[p + 1])) {
      p += 2;
      return j + 1;
    }
    final tail = h.sublist(j).join();
    // آخر كلمة ناقصة لسه بتتنطق: مش غلط دلوقتي.
    if (e.startsWith(tail) || tail.length < 2) return -1;
    return -2;
  }

  var j = 0;
  while (j < strictWords.length && p < expected.length) {
    final r = step(strictWords, j);
    if (r == -1) break;
    if (r == -2) {
      return TasmeeResult(p, errorPos: p, heard: strictWords[j]);
    }
    j = r;
  }

  j = 0;
  while (j < tentativeWords.length && p < expected.length) {
    final r = step(tentativeWords, j);
    if (r < 0) break;
    j = r;
  }
  return TasmeeResult(p);
}
