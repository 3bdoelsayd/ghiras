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
  TasmeeJudge({
    required this.passage,
    this.aligner = const TasmeeAligner(),
    this.strictWindow = false,
    this.strictMode = false,
  });

  final ExpectedPassage passage;
  final TasmeeAligner aligner;

  /// وضع «اقرأ وصحح»: القارئ بيقرا بسرعة والنص قدامه، فلو النافذة اتفتحت
  /// قدام كتير (زي التسميع)، المطابقة بتعدّي على كلمات ويعلّمها صح من غير
  /// ما تتسمع — عشان كده النافذة بتفضل ضيقة (كلمتين قدام بس) في الوضع ده.
  final bool strictWindow;

  /// **نمط صارم**: المؤشر يتحرك كلمة واحدة فقط، لا قفزات على الإطلاق.
  /// النافذة قدام المؤشر بتكون كلمة واحدة بس — أي كلمة أبعد بتكون
  /// محاولة قفز، وممنوع تتسمع.
  final bool strictMode;

  AlignmentResult? last;

  /// عدد الأجزاء اللي ورا بعض اللي ما اتطابق فيها ولا وحدة.
  int _zeroChunks = 0;

  /// Builds the passage from the ayat the page shows, in order. Each ayah is
  /// its unit ids from its start to its stop, the word bar (id 1) between
  /// words, exactly as `assets/tasmee/units` holds them.
  static TasmeeJudge fromAyahs(List<List<int>> ayat,
      {bool strictWindow = false, bool strictMode = false}) {
    return TasmeeJudge(
      passage: ExpectedPassage.fromAyahs(ayat),
      strictWindow: strictWindow,
      strictMode: strictMode,
    );
  }

  /// Forgets the previous take, so the next one starts from a full alignment
  /// instead of a band around where the old take ended.
  void reset() {
    last = null;
    _zeroChunks = 0;
  }

  /// Judged words, indexed by word in the passage.
  List<AlignedWord> get words => last?.words ?? const [];

  /// أقصى كلمة نقدر نطابق فيها قدام المؤشر. النافذة نفسها بتتوسّع حسب طول
  /// اللي اتسمع (كل كلمة ≈ 3 وحدات)، فمطابقة قصيرة ما تقدرش تقفز لآخر الصفحة.
  static const int maxWindowWords = 60;

  /// كام كلمة ورا المؤشر، عشان لو رجع صحّح كلمة.
  static const int windowBackWords = 2;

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

  /// **نمط صارم**: المطابقة بتحصل في نافذة ضيقة جداً — كلمة واحدة قدام
  /// المؤشر بس. ده بيمنع القفزات البعيدة (زي align=27 بينما cursor=2).
  /// النتيجة: أي كلمة أبعد من anchorWord + 1 بتكون ممنوعة من التقدم.
  AlignmentResult judgeStrict(
    TajweedDecoded decoded, {
    bool finalChunk = false,
    int anchorWord = -1,
  }) {
    final heard = heardUnitsOf(decoded);
    final anchor = anchorWord >= 0 ? anchorWord : (last?.cursorWord ?? -1);
    if (anchor < 0) return judge(decoded, finalChunk: finalChunk);

    // النافذة: من أول الكلمة (anchor - windowBackWords) لقدام على قد اللي
    // اتسمع — كل ~٣ وحدات ≈ كلمة. كلمة واحدة قدام كانت نافذة أضيق من الكلام:
    // الجزء الواحد بيغطي ٣-٤ كلمات، فالمؤشر كان بيفضل ورا القارئ للأبد
    // (قياس ١٢ ديسمبر: وقف عند ٥٦ من ١٢٧ في قراية صح). الأمان مش من ضيق
    // النافذة، ده دور cursorLimit: المؤشر مش بيمشي على كلمة من غير دليل
    // مهما وسعت النافذة.
    final firstWord = anchor - windowBackWords > 0
        ? anchor - windowBackWords
        : 0;
    final lastWord = passage.wordCount - 1;
    // نافذة قدام ضيقة: آية واحدة على الأكثر. النافذة الواسعة كانت بتسمح
    // للمطابقة تلاقي كلام شبه اللي بيقوله في آية جاية (آية مكررة) فالمؤشر
    // يقفز آية كاملة وهو لسه ما وصلش.
    var forwardWords = 2 + heard.length ~/ 4;
    if (forwardWords > 6) forwardWords = 6;
    final endWord =
        anchor + forwardWords < lastWord ? anchor + forwardWords : lastWord;

    final startUnit = passage.firstUnitOf(firstWord);
    final endUnit = endWord >= lastWord
        ? passage.units.length
        : passage.firstUnitOf(endWord) + passage.wordUnitCount[endWord];

    // بنستخدم preferExpected عشان المطابقة تفضل قريبة من المؤشر
    final prefer = passage.firstUnitOf(anchor);
    final result = aligner.align(
      passage,
      heard,
      startUnit: startUnit,
      endUnit: endUnit,
      preferExpected: prefer,
    );
    last = result;
    return result;
  }

  AlignmentResult judgeHeard(
    List<HeardUnit> heard, {
    bool finalChunk = false,
    int anchorWord = -1,
  }) {
    final previous = last;
    lastBackwards = false;
    // المرساة: آخر كلمة وصلها المؤشر. من غيرها المطابقة بتقفز.
    // المؤشر اللي على الشاشة هو المرجع، مش مؤشر المطابقة نفسه: لو مطابقة
    // جزء عدّت بعيد، ما تبقاش هي اللي توجّه النافذة في الجزء اللي بعده.
    var anchor = anchorWord >= 0 ? anchorWord : (previous?.cursorWord ?? -1);
    final (startUnit, endUnit) = windowAround(anchor, heard.length);
    final prefer = anchor >= 0 ? passage.firstUnitOf(anchor) : null;
    var result = aligner.align(
      passage,
      heard,
      startUnit: startUnit,
      endUnit: endUnit,
      preferExpected: prefer,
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
          startUnit: startUnit, endUnit: endUnit, preferExpected: prefer);
    }
    // النافذة حوالين المؤشر إما علّمت على كلام، أو ما فسّرتش نص اللي اتسمع:
    // يعني اللي بيقوله مش حوالين المؤشر. يمكن رجع يعيد آية فاتت، فبندوّر في
    // كل الصفحة اللي ورا المؤشر قبل ما نعلّم على أي حاجة.
    // البحث ورا موجود عشان شكوى ٢ ديسمبر: لو رجع يعيد آية فاتت ما يتعلّمش
    // عليها. شغّال في وضع القراءة الضيق كمان.
    if (anchor > 0 && heard.length >= 4) {
      final (backStart, backEnd) = windowBehind(anchor);
      final behind = aligner.align(passage, heard,
          startUnit: backStart, endUnit: backEnd, preferExpected: prefer);
      // لازم المطابقة اللي ورا تشرح اللي اتسمع أحسن من اللي حوالين المؤشر،
      // وإلا كنا بنسحب المؤشر لورا وهو بيقرا عادي (الآيات بتتكرر).
      // القفزة لورا معناها إن النافذة اللي حوالين المؤشر ما فسّرتش أغلب
      // اللي اتسمع (تلتينه). طول ما اللي حوالين المؤشر بيفسّر الكلام،
      // القارئ في مكانه واللي ورا مجرد تفسير تاني لنفس الكلام — والنافذة
      // اللي ورا أكبر، فالـ DP ممكن يوزّع الفراغات غير ويربح وحدة زيادة.
      final int need = (heard.length * 2 + 2) ~/ 3;
      final bool better = behind.matchedUnits >= need &&
          result.matchedUnits < need &&
          behind.matchedUnits >= result.matchedUnits + 4;
      if (better && _cleanBackwards(behind, heard.length, anchor)) {
        last = behind;
        lastBackwards = true;
        return behind;
      }
    }
    // ولا حاجة اتطابقت في النافذة والموديل سمع كلام كتير: يمكن القارئ سبق
    // المؤشر بكتير، فنجرب الصفحة كلها مرة. في وضع القراءة الضيق منعملش كده —
    // القارئ بيقرا ورا بعض وممكن يسبق شوية، بس المطابقة الكاملة كانت بتخليه
    // يعدّي على كلمات من غير ما تتسمع.
    // شبكة الأمان: لو جزئين ورا بعض ما اتطابق فيهم ولا وحدة، يبقى المؤشر
    // اتوه (وقف ودخل تاني بعد سطرين مثلاً) — بنجرب الصفحة كلها.
    if (result.matchedUnits == 0) {
      _zeroChunks++;
    } else {
      _zeroChunks = 0;
    }
    // مفيش ولا وحدة اتطابقت والكلام كتير: نجرب الصفحة كلها.
    // في وضع التسميع ده كان شغال على طول؛ في وضع القراءة الضيق بنسيبه
    // شبكة أمان بس: بعد جزئين ورا بعض، وبشرط إنه يقدّم المؤشر ومش يرجّعه.
    final bool tryFull = heard.length >= 12 &&
        result.matchedUnits == 0 &&
        (!strictWindow || _zeroChunks >= 2);
    if (tryFull) {
      final full = aligner.align(passage, heard, preferExpected: prefer);
      if (!strictWindow) {
        result = full;
      } else if (full.matchedUnits > 0 && full.cursorWord > result.cursorWord) {
        result = full;
      }
      _zeroChunks = 0;
    }
    last = result;
    return result;
  }

  /// حدود النافذة اللي ورا المؤشر: من أول الصفحة لكلمتين بعد المؤشر.
  ///
  /// بنستخدمها بس لما اللي اتسمع ما يتفسّرش حوالين المؤشر، يعني غالباً رجع
  /// يعيد آية فاتت. بتغطي كل اللي ورا لأن الرجوع ممكن يكون أكتر من آيتين،
  /// والمطابقة نفسها رخيصة (DP على الصفحة واللي اتسمع).
  (int, int) windowBehind(int anchorWord) {
    final lastWord = passage.wordCount - 1;
    final endWord = anchorWord + 2 < lastWord ? anchorWord + 2 : lastWord;
    final endUnit = endWord >= lastWord
        ? passage.units.length
        : passage.firstUnitOf(endWord) + passage.wordUnitCount[endWord];
    return (0, endUnit);
  }

  /// مطابقة ورا المؤشر تستاهل إننا نمشي معاها لورا؟ لازم تكون ورا فعلاً،
  /// ونضيفة من غير أي تعليم غلط، ومسنودة بوحدات كفاية.
  ///
  /// وكمان: القفزة لورا ما بتحصلش غير لما الكلمة اللي المؤشر عليها دلوقتي
  /// تكون مش متسمعة في النافذة المحلية. لو القارئ قال الكلمة اللي المؤشر
  /// عليها (وبدون تعليم) يبقى هو في مكانه، واللي ورا مجرد تفسير تاني
  /// لنفس الكلام — وده اللي كان بيخلي المؤشر «يطلع فوق» لوحده وهو بيقرا.
  bool _cleanBackwards(AlignmentResult r, int heardUnits, int anchorWord) {
    if (r.cursorWord < 0) return false;
    if (r.cursorWord >= anchorWord) return false;
    if (r.flagged.isNotEmpty) return false;
    if (r.matchedUnits < 4) return false;
    if (r.matchedUnits * 2 < heardUnits) return false;
    // الرجوع محتاج دليل متسلسل: ٣ كلمات ورا بعض (أو كل اللي اتسمع لو أقل)
    // كل واحدة اتسمع ٦٠٪ من وحداتها على الأقل، وآخرهم الكلمة اللي المؤشر
    // هيروح لها. كلمة واحدة مش كفاية عشان تسحب المؤشر لورا.
    final int matchedWords = r.words.where((w) => w.exact > 0).length;
    if (matchedWords < 2) return false;
    if (!_hasCleanRun(r, r.cursorWord, matchedWords < 3 ? matchedWords : 3)) {
      return false;
    }
    return true;
  }

  /// هل فيه [count] كلمات ورا بعض آخرهم [endWord]، كل واحدة اتسمع منها
  /// [minShare] من وحداتها صح؟
  bool _hasCleanRun(AlignmentResult r, int endWord, int count,
      {double minShare = 0.6}) {
    if (endWord < 0 || endWord >= r.words.length) return false;
    var run = 0;
    for (var w = endWord; w >= 0; w--) {
      final word = r.words[w];
      final ok = !word.flagged &&
          word.units > 0 &&
          word.exact >= (word.units * minShare).ceil();
      if (!ok) break;
      run++;
      if (run >= count) return true;
    }
    return false;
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
    // في وضع القراءة النافذة قدام على قد اللي اتسمع: المحرك بيبعت الشوط
    // كله مرة واحدة (٢٢٣ وحدة ≈ ٧٤ كلمة)، فلو قصّرناها على ٦ كلمات
    // المطابقة ما تلحقش الكلام، وcursorWord بيفضل ورا المؤشر، والمؤشر
    // بيقف خلاص (لوج ١١:٥٩: heard=223 align=8 word=11).
    // الأمان مش من ضيق النافذة دلوقتي: المؤشر مش بيمشي غير على كلمة فيها
    // دليل (cursorLimit)، فالتوسيع مش بيعلّم كلمة ما اتسمعتش.
    if (strictWindow) {
      const strictMin = 6;
      if (forwardWords < strictMin) forwardWords = strictMin;
    }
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
/// الصفحة تكون اتسمعت صح (مش تبديل). من غير الشرط التاني، صوت مش من الآية (أو جلسة ساكتة
/// بمطابقة فاضية) كان بيخلي الشاشة تقول «أتممت التسميع».
bool isPassageComplete({
  required int cursorWord,
  required int lastWord,
  required int exactUnits,
  required int totalUnits,
}) {
  if (lastWord < 0 || totalUnits <= 0) return false;
  if (cursorWord < lastWord) return false;
  return exactUnits >= (totalUnits * 0.8).round();
}

/// تأكيد الخطأ قبل ما الكلمة تحمر: نفس الكلمة لازم تكون اتعلّمت في جزئين ورا
/// بعض. جزء واحد مش دليل — الجزء الواحد بيغطي كلمتين تلاتة بس، والموديل
/// بيلخبط في نص الكلمة عند حدّ الجزء.
///
/// آخر جزء من الشوط مش استثناء. الشوط في التطبيق ممكن يخلص في أي لحظة — سكوت،
/// قلب صفحة، أو المحرك يقفل الجلسة — فلو الجزء الأخير كان بيكفي لوحده، أي كلمة
/// اتلخبطت في الجزء ده كانت بتحمر على طول من غير تأكيد. المستخدم (١١ ديسمبر):
/// «إذا اتسمع ٦٠٪ من وحدات الكلمة صح، الكلمة ما تحمرش أبداً» — وإننا نفوّت
/// غلطة صغيرة أفضل من إننا نتهم قارئ صح.
class FlagGate {
  int? _candidate;
  int _hits = 0;

  /// بيسجّل إن [word] متحمّرة في الجزء الحالي، وبيرجّع true لما تتأكد.
  ///
  /// الكلمة المختلفة عن اللي قبلها بتبدأ العدّ من جديد: التأكيد لازم يكون في
  /// جزئين ورا بعض لنفس الكلمة. مفيش استثناء لآخر جزء في الشوط — عشان كده
  /// مفيش باراميتر بيغيّر القاعدة.
  bool confirm(int word) {
    if (word == _candidate) {
      _hits++;
    } else {
      _candidate = word;
      _hits = 1;
    }
    return _hits >= 2;
  }

  /// شوط جديد: مفيش تأكيد متورّث من الشوط اللي فات.
  void reset() {
    _candidate = null;
    _hits = 0;
  }
}
