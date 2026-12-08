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
/// The band keeps the per-chunk alignment small: after the first pass the next
/// one only looks around where the reader already was, and falls back to a
/// full alignment when the path reaches the edge of that band or the take ends.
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

  /// Forgets the previous take, so the next one starts from a full alignment
  /// instead of a band around where the old take ended.
  void reset() {
    last = null;
  }

  /// Judged words, indexed by word in the passage.
  List<AlignedWord> get words => last?.words ?? const [];

  /// أقصى كلمة نقدر نطابق فيها قدام المؤشر. النافذة نفسها بتتوسّع حسب طول
  /// اللي اتسمع (كل كلمة ≈ 3 وحدات)، فمطابقة قصيرة ما تقدرش تقفز لآخر الصفحة.
  static const int maxWindowWords = 60;

  /// كام كلمة ورا المؤشر، عشان لو رجع صحّح كلمة.
  static const int windowBackWords = 2;

  /// كام كلمة ورا المؤشر بندوّر فيها لما نحس إنه رجع يعيد آية فاتت.
  static const int backWords = 20;

  /// آخر حكم كان رجوع لورا: القارئ رجع يعيد آية فاتت، والمطابقة مشيت معاه
  /// بدل ما تعلّم عليها.
  bool lastBackwards = false;

  AlignmentResult judge(
    TajweedDecoded decoded, {
    bool finalChunk = false,
    int anchorWord = -1,
  }) =>
      judgeHeard(
        heardUnitsOf(decoded),
        finalChunk: finalChunk,
        anchorWord: anchorWord,
      );

  AlignmentResult judgeHeard(
    List<HeardUnit> heard, {
    bool finalChunk = false,
    int anchorWord = -1,
  }) {
    final previous = last;
    lastBackwards = false;
    // المرساة: آخر كلمة وصلها المؤشر. من غيرها المطابقة بتقفز.
    var anchor = previous?.cursorWord ?? -1;
    if (anchor < 0) anchor = anchorWord;
    final (startUnit, endUnit) = windowAround(anchor, heard.length);
    var result = aligner.align(
      passage,
      heard,
      startUnit: startUnit,
      endUnit: endUnit,
      bandFromExpected: finalChunk ||
              previous == null ||
              previous.lastMatchedExpected < 0
          ? null
          : previous.lastMatchedExpected,
      bandFromHeard:
          finalChunk || previous == null || previous.lastMatchedHeard < 0
              ? null
              : previous.lastMatchedHeard,
    );
    if (result.touchedBandEdge) {
      result = aligner.align(passage, heard,
          startUnit: startUnit, endUnit: endUnit);
    }
    // النافذة الحوالين المؤشر مش لاقية اللي بيقوله ومعلّمة على كلمات: يمكن
    // رجع يعيد آية فاتت. بنبص ورا المؤشر قبل ما نعلّم على أي حاجة — لو لقيناه
    // هناك ومطابق تمام، بنمشي معاه لورا وما بنعلّمش.
    if (result.flagged.isNotEmpty && anchor > 0 && heard.length >= 4) {
      final (backStart, backEnd) = windowBehind(anchor);
      final behind = aligner.align(passage, heard,
          startUnit: backStart, endUnit: backEnd);
      if (_cleanBackwards(behind, heard.length, anchor)) {
        last = behind;
        lastBackwards = true;
        return behind;
      }
    }
    // ولا حاجة اتطابقت في النافذة والموديل سمع كلام كتير: يمكن القارئ سبق
    // المؤشر بكتير، فنجرب الصفحة كلها مرة.
    if (result.matchedUnits == 0 && heard.length >= 12) {
      result = aligner.align(passage, heard);
    }
    last = result;
    return result;
  }

  /// حدود النافذة اللي ورا المؤشر: من [backWords] كلمة قبله لكلمتين بعده.
  ///
  /// بنستخدمها بس لما اللي اتسمع ما يتفسّرش حوالين المؤشر، يعني غالباً رجع
  /// يعيد آية فاتت.
  (int, int) windowBehind(int anchorWord) {
    final lastWord = passage.wordCount - 1;
    final firstWord = anchorWord - backWords > 0 ? anchorWord - backWords : 0;
    final endWord = anchorWord + 2 < lastWord ? anchorWord + 2 : lastWord;
    final startUnit = passage.firstUnitOf(firstWord);
    final endUnit = endWord >= lastWord
        ? passage.units.length
        : passage.firstUnitOf(endWord) + passage.wordUnitCount[endWord];
    return (startUnit, endUnit);
  }

  /// مطابقة ورا المؤشر تستاهل إننا نمشي معاه لورا؟ لازم تكون ورا فعلاً،
  /// ونضيفة من غير أي تعليم غلط، ومسنودة بوحدات كفاية.
  bool _cleanBackwards(AlignmentResult r, int heardUnits, int anchorWord) {
    if (r.cursorWord < 0) return false;
    if (r.cursorWord >= anchorWord) return false;
    if (r.flagged.isNotEmpty) return false;
    if (r.matchedUnits < 4) return false;
    if (r.matchedUnits * 2 < heardUnits) return false;
    return true;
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
