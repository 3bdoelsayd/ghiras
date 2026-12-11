import 'dart:math' as math;

/// تتبّع الموضع من النص المتصل اللي المحرك سمعه، مش من وحدات متفرقة.
///
/// شكوى ١١ ديسمبر: «بقول أي كلام وبيكتب الآية اللي تحت». السبب إن الحكم كان
/// بيتاخد من وحدات صوتية متفرقة، والوحدة الواحدة ممكن تتطابق مع أي كلمة في
/// الصفحة. القاعدة هنا: بناخد النص اللي المحرك كتبه، وبنشوف أطول مدى متصل
/// من كلمات الصفحة موجود فيه بالترتيب، وبنسيب المؤشر على آخر المدى ده — ولو
/// مفيش مدى واضح، مفيش تقدم خالص.
class TextTrack {
  const TextTrack({
    required this.startWord,
    required this.endWord,
    required this.matches,
    required this.span,
    required this.runnerUp,
    required this.matchedLetters,
  });

  /// أول كلمة في الصفحة اتطابقت.
  final int startWord;

  /// آخر كلمة في الصفحة اتطابقت — المؤشر بيروح بعدها.
  final int endWord;

  /// عدد الكلمات اللي اتطابقت في المدى.
  final int matches;

  /// طول المدى بالكلمات.
  final int span;

  /// مجموع حروف الكلمات المطابقة: كلمات قصيرة كتير مش دليل.
  final int matchedLetters;

  /// أكبر عدد مطابقات في موضع تاني (عشان نفرّق المطابقة الواضحة من العابرة).
  final int runnerUp;

  double get score => span == 0 ? 0 : matches / span;

  /// المدى لازم يكون حقيقي: ٤ كلمات على الأقل، متصل (مش كلمات متناثرة)،
  /// وفيه حروف كفاية. المطابقة القصيرة بتحصل بالصدفة في أي نص، وكانت بتخلي
  /// المؤشر يمشي على كلام مش قرآن.
  bool get confident =>
      matches >= 4 &&
      matches >= span - 2 &&
      matchedLetters >= 10 &&
      score >= 0.6 &&
      matches - runnerUp >= 2;

  @override
  String toString() =>
      'track($startWord..$endWord m=$matches/$span run=$runnerUp '
      '${score.toStringAsFixed(2)} ok=$confident)';
}

/// بيدوّر على أطول مدى متصل من [pageWords] موجود بالترتيب في [transcript].
///
/// [transcript] هو نص المحرك بعد ما شلنا منه المسافات والحركات (حروف متصلة)،
/// و[pageWords] كلمات الصفحة بنفس الشكل. المقارنة على الكلمة كوحدة: كلمة
/// الصفحة لازم تظهر في النص بعد الكلمة اللي قبلها.
/// حروف «بسم الله الرحمن الرحيم» — بتتشال من أول النص قبل المطابقة، عشان
/// البسملة اللي قبل السورة ما تقدّمش المؤشر ولا تتحسب.
const String basmalaLetters = 'بسماللهالرحمنالرحيم';

TextTrack? trackTranscript({
  required List<String> pageWords,
  required String transcript,
  int nearWord = -1,
  int lookBack = 6,
  int lookAhead = 30,
}) {
  if (pageWords.isEmpty || transcript.isEmpty) return null;
  final said = transcript.startsWith(basmalaLetters)
      ? transcript.substring(basmalaLetters.length)
      : transcript;
  if (said.isEmpty) return null;
  final from = math.max(0, (nearWord < 0 ? 0 : nearWord) - lookBack);
  final to = math.min(pageWords.length - 1, (nearWord < 0 ? 0 : nearWord) + lookAhead);
  if (to < from) return null;

  final runs = <({int start, int last, int matches, int letters})>[];
  for (var start = from; start <= to; start++) {
    var pos = 0;
    var matches = 0;
    var letters = 0;
    var last = -1;
    var gap = 0;
    for (var w = start; w <= to && w < pageWords.length; w++) {
      final word = pageWords[w];
      if (word.length < 2) {
        // حروف مفردة (و، ف) ما تصلحش دليل: بتلاقيها في أي نص.
        gap++;
        if (gap > 1) break;
        continue;
      }
      final at = said.indexOf(word, pos);
      if (at < 0) {
        gap++;
        if (gap > 1) break;
        continue;
      }
      gap = 0;
      matches++;
      letters += word.length;
      last = w;
      pos = at + word.length;
    }
    if (last < 0 || matches == 0) continue;
    runs.add((start: start, last: last, matches: matches, letters: letters));
  }
  if (runs.isEmpty) return null;
  var best = runs.first;
  for (final r in runs) {
    if (r.matches > best.matches) best = r;
  }
  // أقرب موضع تاني مختلف فعلًا: مش بداية قريبة من نفس المدى (البداية اللي
  // بعدها بكلمة هي نفس المطابقة مش موضع تاني).
  var runnerUp = 0;
  for (final r in runs) {
    if (r.start >= best.start - 2 && r.start <= best.last) continue;
    if (r.matches > runnerUp) runnerUp = r.matches;
  }
  return TextTrack(
    startWord: best.start,
    endWord: best.last,
    matches: best.matches,
    span: best.last - best.start + 1,
    runnerUp: runnerUp,
    matchedLetters: best.letters,
  );
}
