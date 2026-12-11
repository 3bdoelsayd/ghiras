/// Word-level alignment for the Ghiras tasmee page.
///
/// Input: the expected unit ids of the passage being recited (the units Quran
/// Lab's `model.reference` gives for the ayah, or the same units precomputed
/// with quran-g2p), and the unit ids the model heard with their confidence.
/// Output: one verdict per expected word, and the word the reader is on.
///
/// Pure Dart: no SDK, no Flutter, no I/O, so it can be tested on its own and
/// dropped into any page. Nothing here talks to the network.
library;

import 'dart:typed_data';

/// The model's 38-token vocabulary.
class UnitIds {
  const UnitIds._();

  static const int blank = 0;
  static const int wordBar = 1;
  static const int firstConsonant = 2;
  static const int lastConsonant = 29;
  static const int ikhfaNasal = 30;
  static const int shortA = 31;
  static const int shortI = 32;
  static const int shortU = 33;
  static const int longAA = 34;
  static const int longII = 35;
  static const int longUU = 36;
  static const int foreign = 37;

  static bool isVowel(int id) => id >= shortA && id <= longUU;

  /// الهمزة: أول حرف ساكن في المفردات، وبتيجي كمان في «الله» (همزة وصل).
  /// الموديل أقل حاجة بيتقنها، فالفرق فيها لوحده ما يعلّمش كلمة.
  static bool isHamza(int id) => id == firstConsonant;

  static bool isConsonant(int id) =>
      id >= firstConsonant && id <= lastConsonant;

  static bool isSound(int id) =>
      isVowel(id) || isConsonant(id) || id == ikhfaNasal || id == foreign;

  /// True for a vowel and the same vowel of the other length.
  static bool sameVowelOtherLength(int a, int b) {
    const pairs = <int, int>{
      shortA: longAA,
      longAA: shortA,
      shortI: longII,
      longII: shortI,
      shortU: longUU,
      longUU: shortU,
    };
    return pairs[a] == b;
  }
}

/// Every threshold the judge uses. Start from the defaults, tune them on real
/// takes, and change them in one place.
class TasmeeConfig {
  const TasmeeConfig({
    this.sameVowelOtherLength = 0.35,
    this.otherVowel = 0.8,
    this.consonantForConsonant = 1.0,
    this.nasalForConsonant = 0.6,
    this.consonantForVowel = 1.2,
    this.foreignForAny = 1.2,
    this.unknownForAny = 0.2,
    this.gapOpen = 0.9,
    this.gapExtend = 0.3,
    this.unknownBelow = 0.5,
    this.evidenceFloor = 0.6,
    this.wordWrongCost = 0.6,
    this.wordWrongFraction = 0.4,
    this.vowelMismatchFlags = false,
    this.mismatchFloor = 0.4,
    this.mismatchCountFlags = 2,
    this.wordSkippedFraction = 0.8,
    this.band = 40,
  });

  /// A vowel heard as the same vowel of the other length, such as a for aa.
  final double sameVowelOtherLength;

  /// Another vowel in place of a vowel.
  final double otherVowel;

  /// One consonant in place of another.
  final double consonantForConsonant;

  /// The ikhfa nasal in place of a consonant, or the reverse.
  final double nasalForConsonant;

  /// A consonant against a vowel.
  final double consonantForVowel;

  /// The foreign-sound token against anything.
  final double foreignForAny;

  /// A token the model was not sure of, against anything.
  ///
  /// لازم تفضل أقل من [gapExtend]: الوحدة اللي اتسمعت والموديل مش متأكد منها
  /// لازم تكون أرخص إنها تتطابق مع المتوقع بدل ما تتعدى كفراغ. لو غليت عن
  /// [gapExtend]، البفر الطويل من وحدات مش متأكد منها بيتفسر كله فراغ والمؤشر
  /// بيقف مكانه — ده اللي كان بيوقف التسميع بعد شوية آيات.
  final double unknownForAny;

  /// Cost of opening a gap (a unit missing on either side).
  final double gapOpen;

  /// Cost of extending a gap by one more unit.
  final double gapExtend;

  /// A token below this confidence is treated as unknown.
  final double unknownBelow;

  /// أقل ثقة نقبلها عشان الوحدة تتحسب «دليل» إن الكلمة اتقالت.
  ///
  /// المحرك بيرجّع وحدات على أي صوت: كلام عادي، نشرة، أو حتى سكوت. الوحدات
  /// دي ثقتها واطية، وكانت بتتطابق مع النص (الوحدة المش متأكد منها رخيصة
  /// في المطابقة) فالمؤشر كان بيمشي لوحده من غير قراية. الوحدة اللي تحت
  /// الحد ده مش دليل: لا بتقدّم المؤشر ولا بتعلّم على كلمة.
  final double evidenceFloor;

  /// A word is "different" at or above this normalised cost...
  final double wordWrongCost;

  /// ...when at least this share of its units was substituted.
  final double wordWrongFraction;

  /// A word is "not recited" at or above this share of deleted units.
  final double wordSkippedFraction;

  /// A wrong short vowel (fatha for damma, and so on) flags the word on its
  /// own, however few units the word has. Length alone (a for aa) never does.
  final bool vowelMismatchFlags;

  /// أقل ثقة نقبلها في وحدة عشان نحسبها «فرق» في الكلمة. أقل من
  /// [unknownBelow] بقصد: الوحدة اللي الموديل مش متأكد منها لوحدها ما تعلمش،
  /// لكن اتنين مختلفين في نفس الكلمة بيعلموا.
  final double mismatchFloor;

  /// عدد الوحدات المختلفة في الكلمة اللي بيعلّمها لوحدها، حتى لو كل واحدة
  /// منهم الموديل مش متأكد منها. «خمسين» وهي بتتقال «خمسون» بتفرّق في
  /// الحركة والياء، فالاثنين بيمسكوا الفرق.
  final int mismatchCountFlags;

  /// Default half-width, in units, of the banded alignment after the first pass.
  final int band;

  /// Cost of putting [heardId] where the passage expects [expectedId].
  double cost(int expectedId, int heardId, {bool heardUnknown = false}) {
    // اللي اتسمع صح مجاني حتى لو الموديل مش متأكد منه: هو سمعه فعلاً.
    if (expectedId == heardId) return 0;
    if (heardUnknown) return unknownForAny;
    if (!UnitIds.isSound(expectedId) || !UnitIds.isSound(heardId)) {
      return foreignForAny;
    }
    final eVowel = UnitIds.isVowel(expectedId);
    final hVowel = UnitIds.isVowel(heardId);
    if (eVowel && hVowel) {
      if (UnitIds.sameVowelOtherLength(expectedId, heardId)) {
        return sameVowelOtherLength;
      }
      return otherVowel;
    }
    if (!eVowel && !hVowel) {
      if (expectedId == UnitIds.foreign || heardId == UnitIds.foreign) {
        return foreignForAny;
      }
      if (expectedId == UnitIds.ikhfaNasal || heardId == UnitIds.ikhfaNasal) {
        return nasalForConsonant;
      }
      return consonantForConsonant;
    }
    return consonantForVowel;
  }
}

/// One unit the passage expects.
class ExpectedUnit {
  const ExpectedUnit({
    required this.id,
    required this.word,
    required this.ayah,
    required this.wordInAyah,
  });

  final int id;

  /// Word index in the whole passage, from 0.
  final int word;

  /// Ayah index inside the passage, from 0.
  final int ayah;

  /// Word index inside its ayah, from 0.
  final int wordInAyah;

  @override
  String toString() => 'u($id w$word a$ayah/$wordInAyah)';
}

/// The passage being recited, as the units the model expects.
class ExpectedPassage {
  ExpectedPassage._(this.units, this.wordAyah, this.wordInAyah);

  final List<ExpectedUnit> units;
  final List<int> wordAyah;
  final List<int> wordInAyah;

  int get wordCount => wordAyah.length;

  /// Build from one or more ayat, each given as the model's unit ids from the
  /// ayah's start to its stop, with the word bar (id 1) between words, exactly
  /// as `model.reference` returns them.
  factory ExpectedPassage.fromAyahs(List<List<int>> ayahsWithBars) {
    final units = <ExpectedUnit>[];
    final wordAyah = <int>[];
    final wordInAyah = <int>[];
    for (var ayah = 0; ayah < ayahsWithBars.length; ayah++) {
      var wordInAyahIndex = -1;
      var open = false;
      for (final id in ayahsWithBars[ayah]) {
        if (id == UnitIds.blank) continue;
        if (id == UnitIds.wordBar) {
          open = false;
          continue;
        }
        if (!open) {
          wordInAyahIndex++;
          open = true;
          wordAyah.add(ayah);
          wordInAyah.add(wordInAyahIndex);
        }
        units.add(ExpectedUnit(
          id: id,
          word: wordAyah.length - 1,
          ayah: ayah,
          wordInAyah: wordInAyahIndex,
        ));
      }
    }
    return ExpectedPassage._(units, wordAyah, wordInAyah);
  }

  /// How many units each word has, indexed by word.
  List<int> get wordUnitCount {
    final counts = List<int>.filled(wordCount, 0);
    for (final unit in units) {
      counts[unit.word]++;
    }
    return counts;
  }

  /// Index of the first unit of [word].
  int firstUnitOf(int word) {
    for (var i = 0; i < units.length; i++) {
      if (units[i].word == word) return i;
    }
    return units.length;
  }
}

/// One unit the model heard.
class HeardUnit {
  const HeardUnit(this.id, [this.confidence = 1.0]);

  final int id;
  final double confidence;

  @override
  String toString() => 'h($id ${confidence.toStringAsFixed(2)})';
}

/// What the page says about a word.
enum WordVerdict {
  /// Nothing to show.
  ok,

  /// A word was recited in place of this one.
  different,

  /// The word was skipped.
  notRecited,
}

/// The judge's result for one expected word.
class AlignedWord {
  const AlignedWord({
    required this.word,
    required this.ayah,
    required this.wordInAyah,
    required this.verdict,
    required this.cost,
    required this.units,
    required this.substituted,
    required this.deleted,
    this.matched = 0,
    this.exact = 0,
  });

  final int word;
  final int ayah;
  final int wordInAyah;
  final WordVerdict verdict;

  /// Substitution and gap cost per unit, normalised by the word's unit count.
  final double cost;
  final int units;
  final int substituted;
  final int deleted;

  /// عدد الوحدات اللي اتسمعت فعلاً في الكلمة. صفر يعني الكلمة اتعدّت
  /// (اتخطّاها) وما اتقالتش.
  final int matched;

  /// عدد الوحدات اللي اتسمعت صح من غير أي تبديل. ده الدليل الحقيقي إن القارئ
  /// قال الكلمة؛ التبديل معناه إنه قال حاجة تانية في نفس المكان.
  final int exact;

  bool get flagged => verdict != WordVerdict.ok;

  @override
  String toString() => 'w$word a$ayah/$wordInAyah ${verdict.name} '
      'cost=${cost.toStringAsFixed(2)} sub=$substituted del=$deleted/$units';
}

/// Everything the page needs after one alignment pass.
class AlignmentResult {
  const AlignmentResult({
    required this.words,
    required this.cursorWord,
    required this.matchedUnits,
    this.exactUnits = 0,
    this.heardUnits = 0,
    this.heardStrongUnits = 0,
    this.strongMatchedUnits = 0,
    this.weakMatchedUnits = 0,
    required this.totalCost,
    required this.touchedBandEdge,
    this.lastMatchedExpected = -1,
    this.lastMatchedHeard = -1,
  });

  final List<AlignedWord> words;

  /// Word the reader is on, or -1 before the first match.
  final int cursorWord;

  /// Expected units that were matched, exactly or not.
  final int matchedUnits;

  /// الوحدات اللي اتسمعت صح من غير تبديل — دليل إن القارئ قال الكلمة فعلاً.
  final int exactUnits;

  /// عدد الوحدات اللي اتسمعت في الجزء ده (بعد استبعاد الفواصل).
  final int heardUnits;

  /// عدد الوحدات اللي الموديل سمعها بثقة كفاية في الجزء ده. مقام النسبة اللي
  /// بتقول إن اللي بيتقال ده قراية فعلًا مش كلام عادي.
  final int heardStrongUnits;

  /// الوحدات اللي اتطابقت والموديل واثق فيها: الدليل اللي بيحرّك المؤشر.
  final int strongMatchedUnits;

  /// وحدات اتطابقت بس بثقة واطية: ما اتحسبتش دليل ولا حكم.
  final int weakMatchedUnits;

  final double totalCost;

  /// True when the banded path reached the edge of its band, so the caller
  /// should align again without a band.
  final bool touchedBandEdge;

  /// Expected unit index of the last match, or -1.
  final int lastMatchedExpected;

  /// Heard unit index of the last match, or -1.
  final int lastMatchedHeard;

  List<AlignedWord> get flagged =>
      words.where((word) => word.flagged).toList(growable: false);
}

class _Op {
  const _Op(this.kind, this.expected, this.heard, this.cost, this.opened);

  static const int match = 0;
  static const int deleted = 1;
  static const int inserted = 2;

  final int kind;
  final int expected;
  final int heard;
  final double cost;
  final bool opened;
}

/// Aligns what the model heard to the passage and judges each word.
class TasmeeAligner {
  const TasmeeAligner([this.config = const TasmeeConfig()]);

  final TasmeeConfig config;

  /// [startUnit] and [endUnit] restrict the alignment to a window of the
  /// passage. The window is what keeps the cursor honest: with only a few heard
  /// units the path costs about the same anywhere in a whole page, so an
  /// unwindowed pass can drop the cursor on unit 700 after five matched units.
  /// Indices in the result stay absolute (in the whole passage).
  AlignmentResult align(
    ExpectedPassage passage,
    List<HeardUnit> heard, {
    int? bandFromExpected,
    int? bandFromHeard,
    int? bandWidth,
    int startUnit = 0,
    int? endUnit,
    int? preferExpected,
  }) {
    final heardUnits = <HeardUnit>[
      for (final unit in heard)
        if (unit.id != UnitIds.blank && unit.id != UnitIds.wordBar) unit,
    ];
    final heardStrongUnits =
        heardUnits.where((u) => u.confidence >= config.evidenceFloor).length;
    final windowStart = startUnit < 0 ? 0 : startUnit;
    final windowEnd = (endUnit ?? passage.units.length) > passage.units.length
        ? passage.units.length
        : (endUnit ?? passage.units.length);
    final n = windowEnd - windowStart;
    final m = heardUnits.length;

    if (n == 0 || m == 0) {
      return AlignmentResult(
        words: _allWords(passage, WordVerdict.ok),
        cursorWord: -1,
        matchedUnits: 0,
        exactUnits: 0,
        heardUnits: heardUnits.length,
        heardStrongUnits: heardStrongUnits,
        totalCost: 0,
        touchedBandEdge: false,
      );
    }

    final useBand = bandFromExpected != null && bandFromHeard != null;
    final delta = useBand ? bandFromHeard - bandFromExpected : 0;
    final band = bandWidth ?? config.band;

    (int, int) bounds(int i) {
      if (!useBand) return (0, m);
      final center = delta + i;
      final lo = center - band;
      final hi = center + band;
      return (lo < 0 ? 0 : lo, hi > m ? m : hi);
    }

    final stride = m + 1;
    final size = (n + 1) * stride;
    final backM = Uint8List(size);
    final backX = Uint8List(size);
    final backY = Uint8List(size);

    const inf = double.infinity;
    var prevM = List<double>.filled(stride, inf);
    var prevX = List<double>.filled(stride, inf);
    var prevY = List<double>.filled(stride, inf);
    var currM = List<double>.filled(stride, inf);
    var currX = List<double>.filled(stride, inf);
    var currY = List<double>.filled(stride, inf);

    // النهاية مش لازم تكون آخر الصفحة: بنختار أرخص نقطة يكون عندها الكلام
    // المسموع كله اتفسّر.
    var bestEnd = inf;
    var bestI = 0;
    var endState = _fromM;
    var bestDistance = 1 << 30;

    /// لما نقطتين بنفس التكلفة، نختار الأقرب للي القارئ واقف عليه، مش أول
    /// واحدة في الصفحة.
    void consider(double cost, int i, int state) {
      if (!cost.isFinite) return;
      final distance =
          preferExpected == null ? 0 : (i - (preferExpected - windowStart)).abs();
      if (cost < bestEnd - 1e-9 ||
          ((cost - bestEnd).abs() <= 1e-9 && distance < bestDistance)) {
        bestEnd = cost;
        bestI = i;
        endState = state;
        bestDistance = distance;
      }
    }

    prevM[0] = 0;
    for (var j = 1; j <= m; j++) {
      prevY[j] = config.gapOpen + (j - 1) * config.gapExtend;
      backY[j] = j == 1 ? _fromM : (_fromY | _extend);
    }

    for (var i = 1; i <= n; i++) {
      currM = List<double>.filled(stride, inf);
      currX = List<double>.filled(stride, inf);
      currY = List<double>.filled(stride, inf);
      final (lo, hi) = bounds(i);
      final expectedId = passage.units[windowStart + i - 1].id;

      for (var j = lo; j <= hi; j++) {
        final at = i * stride + j;

        if (j >= 1) {
          var best = prevM[j - 1];
          var from = _fromM;
          if (prevX[j - 1] < best) {
            best = prevX[j - 1];
            from = _fromX;
          }
          if (prevY[j - 1] < best) {
            best = prevY[j - 1];
            from = _fromY;
          }
          if (best.isFinite) {
            final unit = heardUnits[j - 1];
            final cost = config.cost(
              expectedId,
              unit.id,
              heardUnknown: unit.confidence < config.unknownBelow,
            );
            currM[j] = best + cost;
            backM[at] = from;
          }
        }

        // The expected unit is missing: a gap in what was heard.
        var bestX = inf;
        var fromX = _fromM;
        var openedX = true;
        if (prevM[j].isFinite && prevM[j] + config.gapOpen < bestX) {
          bestX = prevM[j] + config.gapOpen;
          fromX = _fromM;
          openedX = true;
        }
        if (prevX[j].isFinite && prevX[j] + config.gapExtend < bestX) {
          bestX = prevX[j] + config.gapExtend;
          fromX = _fromX;
          openedX = false;
        }
        if (prevY[j].isFinite && prevY[j] + config.gapOpen < bestX) {
          bestX = prevY[j] + config.gapOpen;
          fromX = _fromY;
          openedX = true;
        }
        if (bestX.isFinite) {
          currX[j] = bestX;
          backX[at] = fromX | (openedX ? 0 : _extend);
        }

        // A heard unit the passage does not expect: a gap in the passage.
        if (j >= 1) {
          var bestY = inf;
          var fromY = _fromM;
          var openedY = true;
          if (currM[j - 1].isFinite && currM[j - 1] + config.gapOpen < bestY) {
            bestY = currM[j - 1] + config.gapOpen;
            fromY = _fromM;
            openedY = true;
          }
          if (currY[j - 1].isFinite && currY[j - 1] + config.gapExtend < bestY) {
            bestY = currY[j - 1] + config.gapExtend;
            fromY = _fromY;
            openedY = false;
          }
          if (currX[j - 1].isFinite && currX[j - 1] + config.gapOpen < bestY) {
            bestY = currX[j - 1] + config.gapOpen;
            fromY = _fromX;
            openedY = true;
          }
          if (bestY.isFinite) {
            currY[j] = bestY;
            backY[at] = fromY | (openedY ? 0 : _extend);
          }
        }
      }

      // البدء من أي مكان في الصفحة مجاني. من غير ده، مطابقة في وسط الصفحة
      // كانت بتدفع تمن كل الوحدات اللي قبلها كفراغ، فتبقى أغلى من إن اللي
      // اتسمع كله يتعدّى — والمؤشر بيقف مكانه كل ما يتقدّم.
      currX[0] = 0;
      consider(currM[m], i, _fromM);
      consider(currX[m], i, _fromX);
      consider(currY[m], i, _fromY);

      prevM = currM;
      prevX = currX;
      prevY = currY;
    }

    final ops = <_Op>[];
    var i = bestI;
    var j = m;
    var state = endState;
    var touchedBandEdge = false;

    while (i > 0 || j > 0) {
      if (useBand) {
        final (lo, hi) = bounds(i);
        if ((lo > 0 && j == lo) || (hi < m && j == hi)) touchedBandEdge = true;
      }
      final at = i * stride + j;
      if (state == _fromM) {
        if (i == 0 || j == 0) {
          // Nothing left to match on one side: consume the rest as a gap.
          state = i > 0 ? _fromX : _fromY;
          continue;
        }
        final unit = heardUnits[j - 1];
        final cost = config.cost(
          passage.units[windowStart + i - 1].id,
          unit.id,
          heardUnknown: unit.confidence < config.unknownBelow,
        );
        ops.add(_Op(_Op.match, windowStart + i - 1, j - 1, cost, false));
        state = backM[at];
        i--;
        j--;
      } else if (state == _fromX) {
        if (i == 0) {
          state = _fromY;
          continue;
        }
        final opened = (backX[at] & _extend) == 0;
        ops.add(_Op(
          _Op.deleted,
          windowStart + i - 1,
          j,
          opened ? config.gapOpen : config.gapExtend,
          opened,
        ));
        state = backX[at] & 0x03;
        i--;
      } else {
        if (j == 0) {
          state = _fromX;
          continue;
        }
        final opened = (backY[at] & _extend) == 0;
        ops.add(_Op(
          _Op.inserted,
          i,
          j - 1,
          opened ? config.gapOpen : config.gapExtend,
          opened,
        ));
        state = backY[at] & 0x03;
        j--;
      }
    }

    final ordered = ops.reversed.toList(growable: false);
    return _judge(passage, ordered, bestEnd, touchedBandEdge, heardUnits,
        heardStrongUnits);
  }

  AlignmentResult _judge(
    ExpectedPassage passage,
    List<_Op> ops,
    double totalCost,
    bool touchedBandEdge,
    List<HeardUnit> heardUnits,
    int heardStrongUnits,
  ) {
    // Ops before the first match are the reader starting further in: they are
    // not words he skipped.
    var firstMatch = ops.indexWhere((op) => op.kind == _Op.match);
    if (firstMatch < 0) firstMatch = ops.length;
    var lastMatch = ops.lastIndexWhere((op) => op.kind == _Op.match);

    final unitCount = passage.wordUnitCount;
    final substituted = List<int>.filled(passage.wordCount, 0);
    final deleted = List<int>.filled(passage.wordCount, 0);
    final deletedSound = List<int>.filled(passage.wordCount, 0);
    // كام وحدة من كل كلمة اتطابقت فعلاً (حتى لو بتكلفة).
    final matchedInWord = List<int>.filled(passage.wordCount, 0);
    // كام وحدة اتسمعت صح (بتكلفة صفر) في كل كلمة.
    final exactInWord = List<int>.filled(passage.wordCount, 0);
    // نفس العدّ بس لكل الوحدات، حتى اللي الموديل مش واثق فيها: ده اللي
    // بيحكم على الكلمة (أحمر/صح)، مش اللي بيحرّك المؤشر.
    final allExactInWord = List<int>.filled(passage.wordCount, 0);
    // وحدات اتطابقت والموديل واثق فيها: دليل المؤشر.
    final strongMatchedInWord = List<int>.filled(passage.wordCount, 0);
    // تشكيل غلط: حركة قصيرة مكان حركة قصيرة تانية (مش فرق طول).
    final vowelMismatch = List<int>.filled(passage.wordCount, 0);
    final consonantMismatch = List<int>.filled(passage.wordCount, 0);
    final diffUnits = List<int>.filled(passage.wordCount, 0);
    final cost = List<double>.filled(passage.wordCount, 0);
    var matchedUnits = 0;
    var exactUnits = 0;
    // وحدات اتطابقت بس الموديل مش واثق فيها: لا دليل ولا حكم.
    var weakUnits = 0;
    var strongMatchedUnits = 0;
    var lastMatchedExpected = -1;
    var lastMatchedHeard = -1;

    for (var k = 0; k < ops.length; k++) {
      final op = ops[k];
      if (op.kind == _Op.inserted) continue;
      final word = passage.units[op.expected].word;
      if (op.kind == _Op.match) {
        // المطابقة نفسها بتتحسب زي الأول (الحكم على الكلمة ما يتغيرش)، بس
        // الدليل اللي بيحرّك المؤشر لازم يكون بثقة: الوحدة اللي الموديل مش
        // واثق فيها بتتطابق مع أي صوت، فلو حسبناها دليل المؤشر بيمشي لوحده
        // على كلام عادي أو سكوت.
        final strong =
            heardUnits[op.heard].confidence >= config.evidenceFloor;
        matchedUnits++;
        matchedInWord[word]++;
        if (strong) {
          strongMatchedInWord[word]++;
          strongMatchedUnits++;
        }
        if (!strong) weakUnits++;
        if (op.cost == 0) {
          allExactInWord[word]++;
          exactUnits++;
          exactInWord[word]++;
        }
        lastMatchedExpected = op.expected;
        lastMatchedHeard = op.heard;
        if (op.cost > 0) {
          substituted[word]++;
          cost[word] += op.cost;
          final expectedId = passage.units[op.expected].id;
          final heardId = heardUnits[op.heard].id;
          if (UnitIds.isVowel(expectedId) &&
              UnitIds.isVowel(heardId) &&
              !UnitIds.sameVowelOtherLength(expectedId, heardId) &&
              // وحدة مش متأكد منها ما تعلمش تشكيل غلط: مش عارفين هي إيه أصلاً.
              heardUnits[op.heard].confidence >= config.unknownBelow) {
            vowelMismatch[word]++;
          }
          // حرف بدل حرف: الموديل متأكد إنه سمع حرف تاني، مش حرف مش واضح ولا
          // غنّة (الغنّة بتتسمع ساكن عادي كتير). ده اللي بيمسك «خمسين» وهي
          // بتتقال «خمسون»، أو نون بدل ميم.
          if (!UnitIds.isVowel(expectedId) &&
              !UnitIds.isVowel(heardId) &&
              !UnitIds.isHamza(expectedId) &&
              !UnitIds.isHamza(heardId) &&
              expectedId != UnitIds.ikhfaNasal &&
              heardId != UnitIds.ikhfaNasal &&
              expectedId != UnitIds.foreign &&
              heardId != UnitIds.foreign &&
              heardUnits[op.heard].confidence >= config.unknownBelow) {
            consonantMismatch[word]++;
          }
          // عدّ الفروق اللي الموديل مش متأكد منها كفاية لوحدها: اتنين في نفس
          // الكلمة بيعلموا، وواحد لوحده ما يعلمش.
          final notLengthOnly = !(UnitIds.isVowel(expectedId) &&
              UnitIds.isVowel(heardId) &&
              UnitIds.sameVowelOtherLength(expectedId, heardId));
          if (notLengthOnly &&
              !UnitIds.isHamza(expectedId) &&
              !UnitIds.isHamza(heardId) &&
              expectedId != UnitIds.ikhfaNasal &&
              heardId != UnitIds.ikhfaNasal &&
              expectedId != UnitIds.foreign &&
              heardId != UnitIds.foreign &&
              heardUnits[op.heard].confidence >= config.mismatchFloor) {
            diffUnits[word]++;
          }
        }
        continue;
      }
      // Deleted expected unit.
      if (k < firstMatch || (lastMatch >= 0 && k > lastMatch)) continue;
      deleted[word]++;
      // الحرف الناقص بس هو اللي بيعلّم. الحركة الناقصة والغنّة والمدة مش
      // حرف ناقص: «اللُّؤْلُؤُ» كان بيتعلّم لما الموديل يسيب الحركة الأخيرة
      // أو واحدة من اللام المشددة، والشريط يقول «الكلمة الصحيحة: اللؤلؤ».
      final deletedId = passage.units[op.expected].id;
      final doubled = op.expected > 0 &&
          passage.units[op.expected - 1].word == word &&
          passage.units[op.expected - 1].id == deletedId;
      if (UnitIds.isConsonant(deletedId) &&
          !UnitIds.isHamza(deletedId) &&
          !doubled) {
        deletedSound[word]++;
      }
      cost[word] += op.cost;
    }

    // المؤشر بيتقدم لكلمة لما كل وحداتها تتحسب: اتطابقت أو اتعدّت. كلمة
    // اتسمع جزء منها بس (أو الجزء خلص في نصها) تفضل هي الكلمة الحالية وما
    // تتكشفش، عشان ما نسبقش القارئ.
    // القارئ اللي بيبدأ من نص الصفحة: الكلمات اللي قبله مش «اتخطّت»، فبنبدأ
    // العد من أول كلمة فيها أي دليل.
    var cursorWord = -1;
    var firstEvidence = -1;
    for (var w = 0; w < passage.wordCount; w++) {
      if (matchedInWord[w] + deleted[w] > 0) {
        firstEvidence = w;
        break;
      }
    }
    if (firstEvidence >= 0) {
      cursorWord = firstEvidence - 1;
      for (var w = firstEvidence; w < passage.wordCount; w++) {
        final total = unitCount[w] == 0 ? 1 : unitCount[w];
        if (matchedInWord[w] + deleted[w] < total) break;
        cursorWord = w;
      }
    }

    final words = <AlignedWord>[];
    for (var w = 0; w < passage.wordCount; w++) {
      final count = unitCount[w] == 0 ? 1 : unitCount[w];
      final normalized = cost[w] / count;
      final verdict = _verdictFor(
        count: count,
        substituted: substituted[w],
        deleted: deleted[w],
        normalizedCost: normalized,
        vowelMismatch: vowelMismatch[w],
        consonantMismatch: consonantMismatch[w],
        diffUnits: diffUnits[w],
        deletedSound: deletedSound[w],
        matched: matchedInWord[w],
        exact: allExactInWord[w],
      );
      words.add(AlignedWord(
        word: w,
        ayah: passage.wordAyah[w],
        wordInAyah: passage.wordInAyah[w],
        verdict: verdict,
        cost: normalized,
        units: count,
        substituted: substituted[w],
        deleted: deleted[w],
        matched: matchedInWord[w],
        exact: exactInWord[w],
      ));
    }

    return AlignmentResult(
      words: words,
      cursorWord: cursorWord,
      matchedUnits: matchedUnits,
      exactUnits: exactUnits,
      heardUnits: heardUnits.length,
      heardStrongUnits: heardStrongUnits,
      strongMatchedUnits: strongMatchedUnits,
      weakMatchedUnits: weakUnits,
      totalCost: totalCost,
      touchedBandEdge: touchedBandEdge,
      lastMatchedExpected: lastMatchedExpected,
      lastMatchedHeard: lastMatchedHeard,
    );
  }

  WordVerdict _verdictFor({
    required int count,
    required int substituted,
    required int deleted,
    required double normalizedCost,
    int vowelMismatch = 0,
    int consonantMismatch = 0,
    int diffUnits = 0,
    int deletedSound = 0,
    int matched = 0,
    int exact = 0,
  }) {
    if (deleted / count >= config.wordSkippedFraction) {
      return WordVerdict.notRecited;
    }
    // قاعدة المستخدم (١١ ديسمبر، بعد بلاغ «اللؤلؤ» و«الأكبر»): لو أغلب وحدات
    // الكلمة اتسمعت زي ما هي، الكلمة ما تحمرش مهما كان نوع الفرق — همزة،
    // شدة، مد، أو حتى حرف. الفرق في الأقل هو اللي بيعلّم.
    if (matched > 0 && exact * 10 >= count * 6) {
      return WordVerdict.ok;
    }
    // حرف ناقص من كلمة اتقالت: أي وحدة من وحدات الكلمة ما اتسمعتش وهي في
    // نص اللي اتقال بتعلّم الكلمة. ده اللي بيمسك «ثم قطعنا» بدل «ثم لقطعنا»:
    // اللام اتشالت من أول الكلمة.
    if (deletedSound > 0 && matched > 0) {
      return WordVerdict.different;
    }
    // تشكيل غلط في كلمة اتقالت: بتتعلم على طول، مهما كانت الكلمة قصيرة.
    if (config.vowelMismatchFlags && vowelMismatch > 0 && matched > 0) {
      return WordVerdict.different;
    }
    // حرف متأكد إنه اتقال غلط بدل الحرف الصح، حتى لو باقي الكلمة سليم.
    if (consonantMismatch > 0 && matched > 0) {
      return WordVerdict.different;
    }
    // فرقين أو أكتر في نفس الكلمة، حتى لو الموديل مش متأكد من كل واحد لوحده.
    if (diffUnits >= config.mismatchCountFlags && matched > 0) {
      return WordVerdict.different;
    }
    if (normalizedCost >= config.wordWrongCost &&
        substituted / count >= config.wordWrongFraction) {
      return WordVerdict.different;
    }
    return WordVerdict.ok;
  }

  List<AlignedWord> _allWords(ExpectedPassage passage, WordVerdict verdict) {
    final unitCount = passage.wordUnitCount;
    return [
      for (var w = 0; w < passage.wordCount; w++)
        AlignedWord(
          word: w,
          ayah: passage.wordAyah[w],
          wordInAyah: passage.wordInAyah[w],
          verdict: verdict,
          cost: 0,
          units: unitCount[w],
          substituted: 0,
          deleted: 0,
        ),
    ];
  }
}

const int _fromM = 0;
const int _fromX = 1;
const int _fromY = 2;
const int _extend = 4;
