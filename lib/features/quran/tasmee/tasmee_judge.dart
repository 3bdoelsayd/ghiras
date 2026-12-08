import 'package:quranlab_tajweedformer/quranlab_tajweedformer.dart';

import 'tasmee_align.dart';

/// The words the model heard in a take so far, as the aligner wants them.
List<HeardUnit> heardUnitsOf(TajweedDecoded decoded) {
  return [
    for (final token in decoded.tokens)
      HeardUnit(token.id, token.confidence ?? 1.0),
  ];
}

/// Holds the passage being recited and judges each chunk of a take.
///
/// Each chunk judges the units heard since the reader's last match, in a window
/// that starts where the take's buffer starts and ends a little past the word
/// the reader has reached. Matching the whole take again on every chunk let the
/// cheapest path stall where it was and treat everything after it as a gap,
/// which froze the page while the reader kept reciting.
class TasmeeJudge {
  TasmeeJudge({required this.passage, this.aligner = const TasmeeAligner()});

  final ExpectedPassage passage;
  final TasmeeAligner aligner;

  AlignmentResult? last;

  /// Builds the passage from the ayat the page shows, in order. Each ayah is
  /// its unit ids from its start to its stop, the word bar (id 1) between
  /// words, exactly as `assets/tasmee/units` holds them.
  static TasmeeJudge fromAyahs(List<List<int>> ayat) {
    return TasmeeJudge(
      passage: ExpectedPassage.fromAyahs(ayat),
    );
  }

  /// آخر كلمة وصلها القارئ. بتتحرك لقدام بس: نتيجة جزء واحد بتقف ورا ما
  /// بترجّعش المرساة، لأن النافذة كانت بتنهار على أول الصفحة وتقفل المطابقة
  /// خالص والباقي من الصفحة ما بيتطابقش أبداً.
  int _anchor = 0;

  /// أول توكن في البفر اللي لسه بيتطابق، والكلمة في الصفحة اللي البفر بيبدأ
  /// منها. البفر بيبدأ من أول الجلسة، فالنافذة لازم تبدأ من هناك مش من
  /// المرساة، وإلا المطابقة ما تلاقيش أول الكلام وتقفز لقدام.
  int _heardRawFrom = 0;
  int _heardStartWord = 0;

  /// مكان آخر مطابقة ناجحة في البفر، عشان نعرف «الجديد» اللي لسه بيتطابق.
  int _heardAtLastMatch = 0;

  /// أبعد وحدة في الصفحة اتطابقت فعلاً، من أول الصفحة. بتزيد بس، وبتفضل مع
  /// الجلسات، عشان «خلصت الصفحة» تتحقق من اللي اتطابق مش من المؤشر لوحده.
  int _matchedThrough = 0;

  /// كام وحدة من الصفحة اتطابقت لحد دلوقتي (أبعد نقطة وصلها المطابقة).
  int get matchedUnitsThrough => _matchedThrough;

  /// Forgets the previous take: the next one starts a fresh buffer from where
  /// the reader is.
  void reset() {
    last = null;
    _anchor = 0;
    _heardRawFrom = 0;
    _heardStartWord = 0;
    _heardAtLastMatch = 0;
  }

  /// Judged words, indexed by word in the passage.
  List<AlignedWord> get words => last?.words ?? const [];

  /// أقصى كلمة نقدر نطابق فيها قدام المؤشر.
  static const int maxWindowWords = 60;

  /// كام كلمة ورا المؤشر، عشان لو رجع صحّح كلمة.
  static const int windowBackWords = 2;

  /// كام توكن بنسيبهم ورا آخر مطابقة قبل ما نقطّع أول البفر. البفر بيكبر مع
  /// القراية المتواصلة، والمطابقة على بفر طويل بتغلى مع الوقت؛ التقطيع ده
  /// بيخلّي شغل كل جزء ثابت.
  static const int _keepTokensBehind = 48;

  AlignmentResult judge(
    TajweedDecoded decoded, {
    bool finalChunk = false,
    int anchorWord = -1,
  }) {
    final raw = decoded.tokens;
    // بداية جلسة: البفر بيبدأ من الكلمة اللي القارئ واقف عليها.
    if (last == null && anchorWord > _heardStartWord) {
      _heardStartWord = anchorWord;
    }
    if (anchorWord > _anchor) _anchor = anchorWord;
    final previousCursor = last?.cursorWord ?? -1;
    if (previousCursor > _anchor) _anchor = previousCursor;
    final anchor = _anchor;

    final heard = <HeardUnit>[];
    for (var i = _heardRawFrom; i < raw.length; i++) {
      if (raw[i].id == 0 || raw[i].id == 1) continue;
      heard.add(HeardUnit(raw[i].id, raw[i].confidence ?? 1.0));
    }
    // الجديد من آخر مطابقة: هو اللي بيحدد قد إيه النافذة تتوسّع لقدام.
    var fresh = 0;
    final freshFrom =
        _heardAtLastMatch > _heardRawFrom ? _heardAtLastMatch : _heardRawFrom;
    for (var i = freshFrom; i < raw.length; i++) {
      if (raw[i].id == 0 || raw[i].id == 1) continue;
      fresh++;
    }

    final firstWord = _heardStartWord < anchor - windowBackWords
        ? _heardStartWord
        : anchor - windowBackWords;
    final startUnit = passage.firstUnitOf(firstWord < 0 ? 0 : firstWord);
    var endWord = anchor + 4 + fresh ~/ 2;
    if (endWord > anchor + maxWindowWords) endWord = anchor + maxWindowWords;
    final lastWord = passage.wordCount - 1;
    if (endWord > lastWord) endWord = lastWord;
    final endUnit = endWord >= lastWord
        ? passage.units.length
        : passage.firstUnitOf(endWord) + passage.wordUnitCount[endWord];

    var result = aligner.align(passage, heard,
        startUnit: startUnit, endUnit: endUnit);
    // النافذة ما لقتش مطابقة عدلة: يمكن القارئ سبقها بكتير، فبنجرب من أول
    // البفر لآخر الصفحة. (لو لقيت مطابقة معقولة بنسيبها، حتى لو المؤشر ما
    // اتقدّمش: مطابقة من غير مرساة على ديل قصير بتلاقي مكان غلط.)
    if (result.cursorWord <= anchor && result.matchedUnits < 4) {
      result = aligner.align(passage, heard, startUnit: startUnit);
    }
    // المؤشر ما بيرجعش ورا المرساة، و-1 بيفضل -1 (مفيش مطابقة خالص) عشان
    // الشاشة تقول للقارئ إنها مش لاقية حاجة.
    if (result.matchedUnits > 0 && result.cursorWord < anchor) {
      result = result.withCursor(anchor);
    }
    // رجوع لورا: القارئ بيرجع يعيد آية غلط فيها، فالكلام الجديد (اللي اتسمع من
    // آخر مطابقة) مكانه قبل المؤشر. بنطابق الديل ده على الصفحة كلها، ولو
    // طلع قدامه بثقة كفاية بنمشي معاه — مش بنعلّم على اللي بيعيده.
    if (result.cursorWord <= anchor && fresh > 0) {
      final freshHeard = <HeardUnit>[];
      for (var i = freshFrom; i < raw.length; i++) {
        if (raw[i].id == 0 || raw[i].id == 1) continue;
        freshHeard.add(HeardUnit(raw[i].id, raw[i].confidence ?? 1.0));
      }
      final need = freshHeard.length >= 10
          ? (freshHeard.length * 0.6).ceil()
          : freshHeard.length;
      final wide = aligner.align(passage, freshHeard);
      final startedAt = wide.firstMatchedExpected >= 0
          ? passage.units[wide.firstMatchedExpected].word
          : -1;
      if (wide.matchedUnits >= need &&
          startedAt >= 0 &&
          startedAt < anchor - 1) {
        // بنمشي معاه لورا، والبفر بيبدأ من جديد من مكانه.
        final back = wide.withCursor(startedAt);
        _anchor = startedAt;
        _heardStartWord = startedAt;
        _heardRawFrom = raw.length;
        _heardAtLastMatch = raw.length;
        last = back;
        return back;
      }
    }
    // قفزة أكبر من اللي اتسمع من آخر مطابقة مش تقدّم، دي مطابقة غلط في مكان
    // تاني من الصفحة. المؤشر كان بيقفز لآية بعيدة ويقعد مستني القارئ يوصلها،
    // فالصفحة تتجمّد وهو بيقرأ. القدّم المسموح بيكبر كل جزء من غير مطابقة،
    // فلو القارئ سبق فعلاً المطابقة بتلحقه في كام جزء.
    final allowance = 4 + fresh ~/ 3;
    if (result.matchedUnits > 0 && result.cursorWord > anchor + allowance) {
      result = result.withCursor(anchor);
    }

    final matched = result.lastMatchedExpected;
    if (matched >= 0 && matched + 1 > _matchedThrough) {
      _matchedThrough = matched + 1;
    }
    if (result.cursorWord > anchor) {
      _heardAtLastMatch = raw.length;
      _trimBehind(raw);
    }
    last = result;
    return result;
  }

  /// بيقطّع أول البفر بعد مطابقة ناجحة، وبيحرّك بداية النافذة معاه بعدد
  /// حواجز الكلمات اللي اتفصلت.
  void _trimBehind(List<TajweedToken> raw) {
    final cut = _heardAtLastMatch - _keepTokensBehind;
    if (cut <= _heardRawFrom) return;
    for (var i = _heardRawFrom; i < cut; i++) {
      if (raw[i].id == 1) _heardStartWord++;
    }
    _heardRawFrom = cut;
  }

  /// حدود النافذة (فهرس أول وحدة، وفهرس ما بعد آخر وحدة) حول [anchorWord].
  ///
  /// قدّام المؤشر بنسمح بعدد كلمات على قد اللي المحرك سمعه: [heardUnits] وحدة
  /// ≈ heardUnits/3 كلمة، وزوّدنا هامش. المطابقة القصيرة (5-10 وحدات) ما ينفعش
  /// معاها نافذة بتغطي صفحة كاملة، وإلا الـ DP بيرمي المطابقة في آخر الصفحة.
  (int, int) windowAround(int anchorWord, [int heardUnits = 0]) {
    if (anchorWord < 0) return (0, passage.units.length);
    final lastWord = passage.wordCount - 1;
    final firstWord = anchorWord - windowBackWords > 0
        ? anchorWord - windowBackWords
        : 0;
    var forwardWords = 4 + heardUnits ~/ 2;
    if (forwardWords > maxWindowWords) forwardWords = maxWindowWords;
    final endWord =
        anchorWord + forwardWords < lastWord ? anchorWord + forwardWords : lastWord;
    final startUnit = passage.firstUnitOf(firstWord);
    final endUnit = endWord >= lastWord
        ? passage.units.length
        : passage.firstUnitOf(endWord) + passage.wordUnitCount[endWord];
    return (startUnit, endUnit);
  }

  /// Judges a plain list of heard units, for tests and for a take the app fed
  /// itself.
  AlignmentResult judgeUnits(List<HeardUnit> heard) {
    final result = aligner.align(passage, heard);
    last = result;
    return result;
  }
}

/// هل الصفحة اتقرأت فعلاً؟ المؤشر لازم يوصل لآخر كلمة، وكمان معظم وحدات
/// الصفحة تكون اتطابقت. من غير الشرط التاني، صوت مش من الآية (أو جلسة ساكتة
/// بمطابقة فاضية) كان بيخلي الشاشة تقول «أتممت التسميع».
bool isPassageComplete({
  required int cursorWord,
  required int lastWord,
  required int matchedUnits,
  required int totalUnits,
}) {
  if (lastWord < 0 || totalUnits <= 0) return false;
  if (cursorWord < lastWord) return false;
  return matchedUnits >= (totalUnits * 0.8).round();
}
