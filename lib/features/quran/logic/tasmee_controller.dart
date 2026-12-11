import 'dart:async';
import 'dart:math' as math;

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:quran/quran.dart' as quran;
import 'package:quranlab_tajweedformer/quranlab_tajweedformer.dart';

import '../../quran/data/reciters_data.dart';
import '../../quran/logic/quran_audio_controller.dart';
import '../../quran/logic/reciter_audio_controller.dart';
import '../data/quran_database_service.dart';
import '../data/quran_text.dart';
import '../tasmee/quran_lab_service.dart';
import '../tasmee/tasmee_align.dart';
import '../tasmee/tasmee_judge.dart';
import '../tasmee/tasmee_text_track.dart';
import '../tasmee/word_audio.dart';
import '../tasmee/tasmee_units_source.dart';
import 'tasmee_matcher_v2.dart' show normalizeArabic;

/// ألوان التسميع: الكلمة اللي بيتقراها دلوقتي خضرا، واللي خلصها أسود مكتوب،
/// واللي لسه ماوصلش ليها مخفية. الغلط أحمر.
class TasmeeColors {
  /// أخضر التطبيق الأساسي — بيتقري كويس على ورق المصحف الفاتح.
  static const Color correct = Color(0xFF1A5F4A);

  /// نفس الأخضر بدرجة أفتح على الوضع الليلي.
  static const Color correctDark = Color(0xFF7BD88F);

  /// أحمر الكلمة الغلط (زي ما كان).
  static const Color wrong = Color(0xFFE53935);

  static Color correctFor(bool isDark) => isDark ? correctDark : correct;
}

/// كلمة في صفحة التسميع، مربوطة بكلمة الرسم العثماني اللي بتتقارن بيها.
class TasmeeWord {
  final int surah;
  final int ayah;
  final int wordIndex;
  final bool isEnd; // علامة نهاية الآية
  final String norm; // الكلمة المطبّعة
  final String text; // النص الأصلي للكلمة بالعثماني
  int matchIndex = -1; // ترتيبها في قائمة المقارنة
  TasmeeWord(this.surah, this.ayah, this.wordIndex, this.isEnd, this.norm,
      {this.text = ''});
}

/// تسميع الصفحة بمحرك Quran Lab (TajweedFormer V4).
///
/// المحرك بيسمع الصوت على الجهاز، ويرجّع وحدات صوتية (مش كلام)، فمفيش مقارنة
/// نصّية بين المسموع والمكتوب — وده اللي كان بيعلّم غلط على قراءة صحيحة.
/// الحكم هنا على تطابق الوحدات: الكلمة تتعلّم بس لو اتحرّفت أو مااتسمعتش.
class TasmeeController {
  TasmeeController(this.pageNumber,
      {this.surah, this.revealAll = false, this.silent = false});

  final int pageNumber;

  /// الصفحة اتجهّزت والمطابقة جاهزة (أو لسه). الشريط بيستخدمها عشان يقول
  /// للمستخدم ليه الوضع مشتغلش، بدل ما يفضل ساكت.
  bool get ready => _judge != null;

  /// عدد كلمات الصفحة اللي المطابقة بتمشي عليها.
  int get wordCount => _recited.length;

  /// وضع «قراءة مع التصحيح» في صفحة المصحف: النص كله ظاهر من الأول والمؤشر
  /// بيتحرك عليه، لأن اللي بيقرا من المكتوب مش بيسمّع حفظ. صفحة التسميع
  /// بتفضل زي ما هي: بتخفي اللي جاي.
  final bool revealAll;

  /// من غير أي صوت: مفيش تشغيل للكلمة الصح ولا للآية. وضع القراءة في صفحة
  /// المصحف بيسيب الصوت لصفحة التسميع.
  final bool silent;

  /// لما يكون محدد: التسميع لآيات السورة دي بس اللي على الصفحة (وضع «تسميع
  /// سورة»)، فما يعدّيش لسورة تانية على نفس الصفحة.
  final int? surah;

  /// خلص مقطع التسميع (الصفحة في الوضع العادي، أو صفحة السورة).
  final passageDone = false.obs;

  /// كل كلمات الصفحة بالترتيب، مع علامات نهاية الآيات.
  final List<TasmeeWord> words = [];

  /// كلمات الصفحة اللي عليها نص، بترتيب المقطع اللي بيتسمّع.
  final List<TasmeeWord> _recited = [];

  TasmeeJudge? _judge;

  /// المؤشر الحالي: الكلمة اللي القارئ واقف عليها.
  final cursor = 0.obs;

  /// الكلمات اللي اتقرأت.
  final done = 0.obs;

  /// أبعد كلمة وصلها القارئ. كل اللي لحد هنا بيفضل مكتوب حتى لو رجع يعيد،
  /// واللي بعدها يفضل مخفي عشان التسميع يفضل اختبار.
  final furthest = 0.obs;

  /// موضع الخطأ.
  final errorPos = RxnInt();
  final heard = ''.obs;
  final errorType = RxnString(); // 'not_recited', 'wrong_word'
  final errorHint = ''.obs;

  final listening = false.obs;

  /// بيانات الصفحة لسه بتتجهّز (مش تحميل المحرك).
  final loading = true.obs;

  /// محرك التسميع بيتفتح (أول مرة بتحمّل الموديل).
  final engineLoading = false.obs;

  final message = ''.obs;

  final QuranLabService _service = QuranLabService();

  /// محرك التسميع متاح في البناء ده؟
  ///
  /// لو مش متاح، الصفحة بتتعرض كاملة زي أي صفحة مصحف: مفيش كلمات مخفية ولا
  /// تعتيم، لأن الصفحة مش بتسمّع أصلاً.
  bool get engineAvailable => _service.hasKey;
  TajweedModel? _model;
  TajweedSession? _session;

  bool _active = false;

  /// اللوب اللي بيشغّل الشوطات. اتنين لوب مع بعض بيخنقوا المايك: التاني
  /// بيلاقي الأول لسه ماسك الجلسة، فالشوط الجديد بيقوم من غير صوت.
  Future<void>? _loop;

  /// آخر كلمة مسموحة للتعليم في الجلسة الحالية: اللي بدأت منها.
  int _base = 0;

  /// الجلسة الحالية خلصت بسبب خطأ، فلازم نبدأ واحدة جديدة من موضع الخطأ.
  bool _takeOver = false;

  /// بنوقف فتح جلسات جديدة طول ما صوت القارئ شغال، عشان المايك ما يسمعوش
  /// ويحسبه تسميع.
  bool _holdForAudio = false;

  /// تأكيد الخطأ: كلمة بتتحول أحمر بس لما تتعلّم في جزئين ورا بعض. جزء
  /// واحد مش كفاية — ده اللي كان بيعلّم على قراءة صحيحة. آخر جزء في الشوط
  /// زي أي جزء تاني: الشوط ممكن يخلص في نص كلمة.
  final FlagGate _flagGate = FlagGate();

  /// طلب إعادة الآية بصوت القارئ، بينفذ بعد ما الجلسة تقفل وتسيب المايك.
  int? _replayPos;

  /// الكلمة اللي صوت تصحيحها اتشغّل خلاص في الخطأ المفتوح ده. بنستخدمها
  /// عشان الصوت ما يتكررش مع كل محاولة: المستخدم طلب «استنى عليا لحد ما
  /// افتكر وأقرا» — يعني صوت واحد لكل كلمة غلط، وبعدها سكوت.
  int? _playedReplayPos;

  /// السورة اللي بتتسمع دلوقتي (لو فيه)، عشان الزرار يبان واقف.
  final playingSurah = Rxn<int>();

  /// صوت التصحيح مش متاح (ملف الكلمة مش موجود أو مفيش نت).
  final audioUnavailable = false.obs;

  int _speechChunks = 0;

  /// محاولات فتح المايك اللي فشلت ورا بعضها.
  int _listenFailures = 0;

  /// آخر مطابقة، عشان «خلصت» تتأكد إن الصفحة اتقرأت فعلاً مش بس المؤشر وصل.
  AlignmentResult? _lastResult;

  /// تشخيص: أبعد كلمة سمحنا بيها في آخر جزء، وهل اترفضت قفزة.
  int _lastTarget = 0;
  bool _lastRefused = false;

  /// الجلسات اللي اتقفلت خلاص، عشان ما نقفلش واحدة مرتين.
  final Set<TajweedSession> _closedTakes = {};

  /// بنسيب الجلسة تقفل بـ finish ومابنستدعيش cancel خالص.
  ///
  /// الـ SDK بيرمي TajweedError(cancelled) جوه coroutine بتاعته لو الجلسة
  /// خلصت أو اتلغت قبل كده، والرمية دي مش بتمسكها الـ try/catch بتاعتنا
  /// (بتحصل على DefaultDispatcher) فبتوقّع التطبيق كله. finish آمنة على
  /// جلسة شغالة وعلى جلسة خلصت لوحدها.
  Future<void> _endTake(TajweedSession? session) async {
    if (session == null) return;
    if (!_closedTakes.add(session)) return;
    try {
      await session.finish();
    } catch (_) {}
    // الجلسة اللي قفلت سابت فئة الصوت على .record، فبنرجّع التشغيل.
    await _restorePlaybackSession();
    // القفل نفسه محتاج لحظة عند المحرك (فك الـAudioRecord). بنستنى بعد
    // finish مش قبله: لو استنينا قبله، الجلسة ممكن تكون خلصت لوحدها في
    // الوقت ده، والقفل بييجي متأخر وبيتصادم مع فتح المايك بتاع الشوط
    // الجديد — والنتيجة شوط بيفتح ومابيوصلوش صوت (speech=false heard=0).
    await Future.delayed(const Duration(milliseconds: 150));
  }

  /// iOS: محرك التسميع بيحط جلسة الصوت على `AVAudioSession.Category.record`
  /// (تسجيل بس، من غير أي مخرج صوت) في أول كل شوط، وبيقفل الجلسة بـ
  /// `setActive(false)` من غير ما يرجّع الفئة اللي كانت قبلها. يعني بعد أول
  /// شوط، أي صوت بيتشغّل في التطبيق بيشتغل على جلسة مالهاش مخرج = صامت،
  /// والتشغيل بيمشي عادي كأنه شغال.
  ///
  /// فبنرجّع فئة التشغيل (زي اللي main بيحطها) قبل أي تشغيل. `.playback`
  /// بتروح للسماعة ومابتتأثرش بزرار الصامت، عكس `.record`.
  Future<void> _restorePlaybackSession() async {
    if (defaultTargetPlatform != TargetPlatform.iOS) return;
    try {
      final session = await AudioSession.instance;
      // الفئة بس، من غير تفعيل. تفعيل الجلسة هنا (setActive(true)) بين
      // الشوطين بيقفل مسار الإدخال بتاع المايك، والشوط اللي بعده بيقوم
      // من غير ما يسمع حاجة — والمحرك بيفضل ساكت والنص بيقف مكانه.
      // التشغيل نفسه (audioplayers) بيفعّل الجلسة لوحده لما يشتغل، وبيقفلها
      // لما يخلص، فمش محتاجين نفعّلها إحنا.
      await session.configure(const AudioSessionConfiguration.music());
    } catch (_) {}
  }

  int _retryCount = 0;

  /// كام جزء ورا بعض المؤشر ما اتحركش فيهم. بعد جزئين بنسمح بقفزة إنقاذ
  /// (المطابقة ضاعت، مثلاً البداية اتحسبت غلط)، والكلمات المتخطّاة ما
  /// تتعلّمش — الكشف بيقف عندها وهي اللي يقراها بعد كده.
  int _stuckChunks = 0;
  /// آخر هدف اتطلب من المطابقة في الجزء اللي فات. التقدم بيتأكد لما الهدف
  /// يفضل زي ما هو جزءين ورا بعض.
  int _pendingTarget = -1;

  /// شوطات ورا بعض المايك فيها مفتوح والمحرك مش واصلوش صوت.
  int _deafTakes = 0;

  /// كام جزء والمؤشر واقف على نفس الكلمة والكلام بيزيد.
  int _stallChunks = 0;

  /// عدد الوحدات المسموعة في آخر جزء، عشان نعرف إذا الكلام زاد ولا لأ.
  int _lastHeardCount = 0;
  static const _maxRetries = 2;

  // ─── تحميل بيانات الصفحة ──────────────────────────────────────────────────

  static Map<String, List<String>>? _uthmaniCache;

  static Map<String, List<String>> _uthmaniByAyah() {
    return _uthmaniCache ??= {
      for (final v in quranText)
        '${v['surah_number']}:${v['verse_number']}':
            (v['content'] as String).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList(),
    };
  }

  Future<void> load() async {
    loading.value = true;
    final lines = await QuranDatabaseService.getPageLines(pageNumber);
    final uthmani = _uthmaniByAyah();
    words.clear();
    _recited.clear();
    _judge = null;

    // الآيات اللي على الصفحة بالترتيب، وكلمات كل آية اللي ظاهرة عليها.
    final ayahOrder = <String>[];
    final shownWords = <String, List<int>>{};

    for (final line in lines) {
      for (final w in line.words) {
        final list = uthmani['${w.surah}:${w.ayah}'] ?? const <String>[];
        final isEnd = w.wordIndex > list.length;
        final originalText = isEnd
            ? ''
            : (w.wordIndex <= list.length ? list[w.wordIndex - 1] : w.text);
        final tw = TasmeeWord(w.surah, w.ayah, w.wordIndex, isEnd,
            isEnd ? '' : normalizeArabic(originalText),
            text: originalText);
        if (!isEnd && tw.norm.isNotEmpty && (surah == null || w.surah == surah)) {
          tw.matchIndex = _recited.length;
          _recited.add(tw);
          final key = '${w.surah}:${w.ayah}';
          if (!shownWords.containsKey(key)) {
            ayahOrder.add(key);
            shownWords[key] = <int>[];
          }
          shownWords[key]!.add(w.wordIndex);
        }
        words.add(tw);
      }
    }

    // مقطع التسميع: وحدات الآيات اللي على الصفحة، بالكلمات الظاهرة بس.
    final ayat = <List<int>>[];
    for (final key in ayahOrder) {
      final parts = key.split(':');
      final surah = int.parse(parts[0]);
      final ayah = int.parse(parts[1]);
      final ayahWords = await TasmeeUnitsSource.ayahWords(surah, ayah);
      if (ayahWords == null) {
        message.value = 'بيانات الآية $key مش موجودة';
        loading.value = false;
        return;
      }
      final shown = shownWords[key]!;
      final from = shown.reduce(math.min);
      final to = shown.reduce(math.max);
      if (from < 1 || to > ayahWords.length) {
        message.value = 'تعذّر تجهيز الآية $key';
        loading.value = false;
        return;
      }
      ayat.add(TasmeeUnitsSource.joinWords(
        [for (var i = from; i <= to; i++) ayahWords[i - 1]],
      ));
    }

    if (ayat.isEmpty) {
      message.value = 'الصفحة دي مفيهاش آيات';
      loading.value = false;
      return;
    }

    // في وضع «اقرأ وصحح» (revealAll) النافذة بتبقى ضيقة: القارئ بيقرا بسرعة
    // والنص قدامه، فلو اتفتحت قدام كتير المطابقة بتعدّي على كلمات غلط.
    final judge = TasmeeJudge.fromAyahs(ayat, strictWindow: revealAll);
    if (judge.passage.wordCount != _recited.length) {
      message.value = 'تعذّر تجهيز الصفحة (كلمات الآية مختلفة)';
      loading.value = false;
      return;
    }

    _judge = judge;
    loading.value = false;
  }

  // ─── شكل الكلمة ───────────────────────────────────────────────────────────

  /// شكل الكلمة: اللي بيتقراها دلوقتي خضرا، واللي وصلها بيفضل أسود مكتوب،
  /// واللي لسه ماوصلش ليها مخفي. الغلط أحمر.
  TextStyle? styleFor(int surah, int ayah, int wordIndex, bool isDark) {
    if (loading.value) return null;

    // مفيش تسميع شغال: الصفحة بتتقري عادي والنص كله ظاهر. قبل كده كانت
    // الكلمات اللي بعد المؤشر تفضل مخفية حتى والمحرك مش متاح، فالصفحة كانت
    // تبان فاضية (أرقام الآيات بس).
    if (!engineAvailable) return null;

    TasmeeWord? w;
    for (final x in words) {
      if (x.surah == surah && x.ayah == ayah && x.wordIndex == wordIndex) {
        w = x;
        break;
      }
    }
    if (w == null) return null;

    final normal = isDark ? Colors.white : Colors.black;

    // Ayah-end markers always visible
    if (w.isEnd) return TextStyle(color: normal);
    if (w.matchIndex < 0) return TextStyle(color: normal);

    // Error word: red background
    if (errorPos.value != null && w.matchIndex == errorPos.value) {
      return const TextStyle(
        color: Colors.white,
        backgroundColor: TasmeeColors.wrong,
        fontWeight: FontWeight.bold,
      );
    }

    // الكلمة اللي هو بيقولها دلوقتي: هي بس اللي خضرا.
    //
    // اللون بس، من غير underline وتقيل، عشان الكلمة ما تغيّرش عرضها وهي
    // بتتنقل — السطر مايتحركش والمؤشر ما يقفزش.
    if (w.matchIndex == cursor.value) {
      // المؤشر: لون أخضر وخلفية خضرا خفيفة، عشان يتشاف وسط نص كله بنفس
      // اللون من غير ما عرض الكلمة يتغير (الخلفية مش بتزحزح السطر).
      final cursorColor = TasmeeColors.correctFor(isDark);
      return TextStyle(
        color: cursorColor,
        backgroundColor: cursorColor.withOpacity(isDark ? 0.24 : 0.18),
      );
    }

    // اللي قراه خلاص بيفضل مكتوب أسود، حتى لو رجع لورا يعيد آية.
    if (w.matchIndex <= furthest.value) return TextStyle(color: normal);

    // وضع القراءة: النص كله مكتوب وثابت، مفيش كلمة بتتشال.
    if (revealAll) return TextStyle(color: normal);

    // صفحة التسميع: اللي لسه ماوصلوش مخفي، لأنه بيسمّع من حفظه.
    return const TextStyle(
      color: Colors.transparent,
      decoration: TextDecoration.none,
    );
  }

  String get correctWordForError {
    if (errorPos.value == null) return '';
    for (final w in _recited) {
      if (w.matchIndex == errorPos.value) return w.text;
    }
    return '';
  }

  /// الآية كلها اللي فيها الكلمة الغلط، عشان تتعرض تحت الكلمة الصحيحة.
  String get ayahTextAtError {
    final pos = errorPos.value;
    if (pos == null || pos < 0 || pos >= _recited.length) return '';
    final w = _recited[pos];
    final parts = <String>[];
    for (final x in words) {
      if (x.surah == w.surah && x.ayah == w.ayah && x.text.isNotEmpty) {
        parts.add(x.text);
      }
    }
    return parts.join(' ');
  }

  /// الكلمة الصحيحة المتوقعة عند الخطأ
  String get expectedWordAtError {
    final pos = errorPos.value;
    if (pos == null || pos < 0 || pos >= _recited.length) return '';
    return _recited[pos].norm;
  }

  // ─── الاستماع ─────────────────────────────────────────────────────────────

  Future<void> start() async {
    if (loading.value || engineLoading.value || _active) return;
    if (_judge == null) {
      message.value = 'الصفحة لسه بتتجهّز، استنى لحظة';
      return;
    }
    if (!_service.hasKey) {
      message.value =
          'محرك التسميع مش متاح في النسخة دي — الصفحة بتتقري عادي';
      return;
    }

    _clearError();
    _retryCount = 0;
    _flagGate.reset();
    audioUnavailable.value = false;
    heard.value = '';
    message.value = '';

    if (_model == null) {
      engineLoading.value = true;
      message.value = 'بنجهّز محرك التسميع أول مرة (تحميل مرة واحدة)...';
      try {
        _model = await _service.load(onProgress: (done, total) {
          if (total > 0) {
            message.value =
                'بنجهّز محرك التسميع ${(done * 100 / total).round()}%';
          }
        });
      } on TajweedError catch (e) {
        engineLoading.value = false;
        debugPrint('[tasmee] model error code=${e.code} message=${e.message}');
        final diag = await _service.diagnoseText();
        message.value = '${tasmeeMessageFor(e.code)}\n(${e.code})\n$diag';
        return;
      } catch (_) {
        engineLoading.value = false;
        message.value = 'حصلت مشكلة في تشغيل محرك التسميع';
        return;
      }
      engineLoading.value = false;
    }

    // لو فيه لوب قديم لسه بيقفل جلسته، بنستناه يسيب المايك قبل ما نفتح
    // واحد جديد. ده اللي كان بيخلّي «وقف وبعدين شغّل» مابيشتغلش على iOS:
    // اللوب القديم كان بيفضل شغال، والشوط الجديد بيلاقي المايك مشغول.
    final previous = _loop;
    if (previous != null) {
      try {
        await previous.timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
    if (_active) return;

    _holdForAudio = false;
    _replayPos = null;
    _takeOver = false;
    _active = true;
    listening.value = true;
    message.value = 'جاري الاستماع... اقرأ الآن';
    final loop = _runTakes();
    _loop = loop;
    unawaited(loop.whenComplete(() {
      if (identical(_loop, loop)) _loop = null;
    }));
  }

  /// فحص المحرك من غير المايك: عيّنة صوت جاهزة من الـ SDK بتمر على نفس
  /// المحرك. لو العيّنة طلعت صوت ومطابقة يبقى المحرك سليم والمشكلة في التقاط
  /// المايك؛ ولو العيّنة فاضية يبقى المشكلة في المحرك/الموديل نفسه.
  Future<void> selfTest() async {
    if (_active || listening.value || loading.value) return;
    final model = _model;
    if (model == null) {
      message.value = 'شغّل التسميع مرة الأول عشان نحمّل المحرك';
      return;
    }
    final clips = _service.sampleClips;
    if (clips.isEmpty) {
      message.value = 'مفيش عيّنة صوت على الجهاز للفحص';
      return;
    }
    message.value = 'بنجرّب المحرك بعيّنة صوت (من غير مايك)...';
    var chunks = 0, speech = 0, tokens = 0;
    String? code;
    try {
      final session =
          await _service.listenFromClip(model: model, clip: clips.first);
      final sub = session.events.listen((event) {
        if (event is TajweedEnded) code = event.error?.code;
      });
      await for (final chunk in session.chunks) {
        chunks++;
        if (chunk.speech) speech++;
        tokens +=
            chunk.decoded.tokens.where((t) => t.id != 0 && t.id != 1).length;
        if (chunks >= 400) break;
      }
      await sub.cancel();
    } catch (e) {
      message.value = 'فحص المحرك فشل: $e';
      return;
    }
    debugPrint('[tasmee] selftest chunks=$chunks speech=$speech tokens=$tokens code=$code');
    message.value = 'فحص المحرك: أجزاء $chunks · صوت $speech · كلمات $tokens'
        '${code != null ? ' · $code' : ''}';
  }

  /// جلسة ورا جلسة: المحرك بيقفل الجلسة لو سكت القارئ أو حصل خطأ، فبنفتح
  /// واحدة جديدة من مكان المؤشر. الجلسة اللي خلصت لوحدها مش بنلغيها، ومفيش
  /// مكان تاني بيلغي غير اللوب ده — الإلغاء من مكانين كان بيوقّع التطبيق.
  /// مفيش صوت شغّال دلوقتي: لا تلاوة من التطبيق، ولا تصحيح بيتشغّل، ولا
  /// تشغيل من صفحة المصحف. بيرجع true لما نسمح للمايك يفتح.
  ///
  /// السبب: لو المستخدم شغّل قارئ من التطبيق أو من موبايل تاني والمايك
  /// سامع، المطابقة بتقارن صوت القارئ بالنص وتعلّم عليه غلط.
  bool _silentAudioCheck() {
    if (_holdForAudio) return false;
    if ((playingSurah.value ?? 0) != 0) return false;
    try {
      if (Get.isRegistered<QuranAudioController>() &&
          Get.find<QuranAudioController>().isPlaying.value) {
        return false;
      }
      if (Get.isRegistered<ReciterAudioController>() &&
          Get.find<ReciterAudioController>().isPlaying.value) {
        return false;
      }
    } catch (_) {
      // مفيش كنترولر مسجّل: مفيش صوت من التطبيق.
    }
    return true;
  }

  Future<void> _runTakes() async {
    try {
      while (_active) {
        final replay = _replayPos;
        if (replay != null) {
          _replayPos = null;
          _playedReplayPos = replay;
          await _playCorrectAyah(replay);
          continue;
        }
        if (_holdForAudio) {
          // بنشيك كل ١٢٠ms بدل ٢٥٠: أول ما صوت القارئ يخلص، الشوط
          // الجديد يفتح في أقل من ربع ثانية — ده الفرق بين «مفيش وقفة»
          // و«المايك قفل شوية».
          await Future.delayed(const Duration(milliseconds: 120));
          continue;
        }
        // أي صوت شغال (تلاوة من التطبيق أو تصحيح) — المايك مايشتغلش
        // عشان ما يسمعش القارئ ويعلّم على القارئ إنه غلط. ده كان بيحصل
        // لما المستخدم يشغّل شيخ بيقرا: المايك كان بيفضل شغال والنظام
        // بيعلّم على القارئ بدل ما يستنى.
        if (!_silentAudioCheck()) {
          await Future.delayed(const Duration(milliseconds: 120));
          continue;
        }
        final model = _model;
        if (model == null) break;
        _base = cursor.value;
        _takeOver = false;
        _speechChunks = 0;
        // بنصفّر الـ judge كل شوط: الـ band القديم بيفضل مقيّد الشوط الجديد
        // وممكن يجمّد المؤشر.
        _judge?.reset();

        TajweedSession session;
        try {
          session = await _service.listen(model: model);
          _listenFailures = 0;
        } on TajweedError catch (e) {
          message.value = tasmeeMessageFor(e.code);
          break;
        } catch (_) {
          // فشل عابر في فتح المايك (جلسة صوت لسه بتتقفل بعد شوط أو تشغيل):
          // بنحاول تاني بدل ما نوقف التسميع كله. المحاولات المتكررة بس هي
          // اللي بتوقف.
          _listenFailures++;
          if (_listenFailures >= 3) {
            message.value = 'حصلت مشكلة في تشغيل المايك';
            break;
          }
          await Future.delayed(const Duration(milliseconds: 400));
          continue;
        }
        _session = session;

        var ended = false;
        String? endCode;
        final events = session.events.listen((event) {
          if (event is TajweedEnded) {
            ended = true;
            endCode = event.error?.code;
          } else if (event is TajweedInterrupted) {
            // مايك اتقفل من تطبيق تاني أو مسار الصوت اتغير: بنكمّل، بس بنقول
            // للقارئ ليه الصوت وقف.
            debugPrint('[tasmee] interrupted cause=${event.cause.name}');
            if (listening.value && event.cause == TajweedInterruptionCause.interruption) {
              message.value = 'المايك اتقفل من تطبيق تاني — بنكمل لما يرجع';
            }
          } else if (event is TajweedResumed) {
            debugPrint('[tasmee] resumed');
            if (listening.value) message.value = 'جاري الاستماع... اقرأ الآن';
          } else if (event is TajweedSpeechEnded) {
            debugPrint('[tasmee] silence ${event.silenceMs}ms at ${event.atMs}ms');
          }
        });

        var chunkCount = 0;
        var maxHeard = 0;
        try {
          await for (final chunk in session.chunks) {
            if (!_active) break;
            chunkCount++;
            final heardNow = chunk.decoded.tokens
                .where((t) => t.id != 0 && t.id != 1)
                .length;
            if (heardNow > maxHeard) maxHeard = heardNow;
            _onChunk(chunk);
            if (_takeOver) break;
          }
        } catch (_) {
          // جلسة اتقفلت أو اتلغت: اللي بعدها بيبدأ واحدة جديدة.
        } finally {
          await events.cancel();
        }

        debugPrint('[tasmee] take end chunks=$chunkCount '
            'speech=$_speechChunks maxHeard=$maxHeard cursor=${cursor.value} '
            'code=$endCode');

        // الشوط اللي ما فيهوش أي صوت خالص مع إنه جاب أجزاء: المايك مفتوح
        // عند النظام بس الصوت مش واصل للمحرك. لو اتكرر شوطين ورا بعض،
        // بنقوله يقفل الوضع ويفتحه تاني بدل ما يفضل يقرا ومافيش حاجة بتتكتب.
        if (chunkCount > 5 && _speechChunks == 0) {
          _deafTakes++;
        } else if (_speechChunks > 0) {
          _deafTakes = 0;
    _stallChunks = 0;
    _lastHeardCount = 0;
        }
        if (_deafTakes >= 2) {
          message.value =
              'المايك مش واصل للمحرك — اقفل وضع القراءة وافتحه تاني';
        }

        // الجلسة اللي خلصت لوحدها بيكون المحرك سابها، فمابنلغيهاش.
        if (!ended) {
          await _endTake(session);
        }
        _session = null;

        if (endCode != null) {
          message.value = tasmeeMessageFor(endCode!);
        }
        if (!_active) break;
        // بين الشوطات: بنستنى لحظة كفاية عشان المحرك يفك المايك بتاع الشوط
        // اللي خلص ويفتح واحد جديد. ٣٠٠ms في الحالة العادية، وأقل شوية لو
        // ده استئناف بعد خطأ/إعادة عشان ما يحسّش إن التسميع وقف. ولو
        // الشوطين اللي فاتوا كانوا صامتين بنستنى أكتر.
        final settleMs = _deafTakes >= 2 ? 1000 : (_takeOver ? 150 : 300);
        await Future.delayed(Duration(milliseconds: settleMs));
      }
    } catch (_) {
      message.value = 'حصلت مشكلة في التسميع، اضغط ابدأ تاني';
    } finally {
      // لو حد شغّل من جديد في الوقت ده، الحالة بتاعته هي اللي تفضل.
      if (!_active) listening.value = false;
    }
  }

  void _onChunk(TajweedChunk chunk) {
    // بعد الإيقاف أو الخروج من الشاشة مفيش حكم على أي جزء: الجلسة بتتقفل
    // والجزء اللي في الطريق ما يحركش المؤشر.
    if (!_active) return;
    final judge = _judge;
    if (judge == null) return;
    final decoded = chunk.decoded;
    final result = judge.judge(decoded,
        finalChunk: decoded.isFinal, anchorWord: cursor.value);
    _lastResult = result;

    // تشخيص: بيبان في logcat بوسم tasmee، وبيقول إذا كان المحرك سامع صوت
    // أصلاً، وإذا كان سامع حاجة مش مطابقة للآية.
    final heard = decoded.tokens.where((t) => t.id != 0 && t.id != 1).length;
    final heardGrew = heard > _lastHeardCount;
    _lastHeardCount = heard;
    // بوابة سكوت محلية من إطارات الموديل نفسها (٤٠ مللي لكل إطار): نسبة
    // الإطارات اللي أعلى احتمال فيها «فراغ» بتقيس إن الجزء ده فيه صوت
    // فعلاً. مش معتمدة على علم speech بتاع المحرك (اللوج أثبت إنه بيقول
    // speech=true على سكوت).
    final perChunkFrames = ((chunk.endMs - chunk.startMs) / 40).round();
    final audible = chunkHasSound(
      frames: decoded.frames,
      firstFrame: chunk.firstFrame,
      frameCount: perChunkFrames,
    );
    _apply(result,
        finalChunk: decoded.isFinal,
        heardGrew: heardGrew,
        said: decoded.text,
        speech: chunk.speech && audible);
    if (chunk.speech) _speechChunks++;
    debugPrint('[tasmee] chunk=${chunk.index} speech=${chunk.speech} '
        'heard=$heard align=${result.cursorWord} '
        'flag=${result.flagged.map((w) => '${w.word}:${w.verdict.name}').toList()} '
        'exact=${result.exactUnits}/${judge.passage.units.length} '
        'word=${cursor.value} target=$_lastTarget '
        'refused=$_lastRefused heard=${result.heardUnits} '
        'strong=${result.heardStrongUnits} pend=$_pendingTarget '
        'text=${decoded.text}');
    if (listening.value &&
        errorPos.value == null &&
        result.cursorWord < 0 &&
        chunk.index % 4 == 0) {
      message.value = 'تشخيص · جزء ${chunk.index} · '
          'صوت ${_speechChunks > 0 ? "أيوه" : "لأ"} · سمعت $heard';
    }
    if (_speechChunks == 0 && chunk.index >= 6 && listening.value) {
      message.value = 'المايك مش واصل للمحرك — اتأكد من إذن المايك ومن إن الصوت عالي';
    } else if (result.cursorWord < 0 && _speechChunks > 0 &&
        chunk.index >= 8 && listening.value) {
      message.value = 'سمعت صوت بس مش عارف يطابقه — قرب من المايك واقرأ بصوت أوضح';
    }
  }

  void _apply(AlignmentResult result,
      {required bool finalChunk,
      bool heardGrew = false,
      String said = '',
      bool speech = true}) {
    // رجع يعيد آية فاتت: المؤشر بيرجع معاه والخطأ المفتوح بيتشال، بدل ما التطبيق
    // يعلّم على الكلام الصح ويشدّه قدام.
    final judge = _judge;
    if (judge != null &&
        judge.lastBackwards &&
        result.cursorWord >= 0 &&
        result.cursorWord < cursor.value) {
      cursor.value = result.cursorWord;
      done.value = result.cursorWord;
      _clearError();
      _retryCount = 0;
      message.value = 'رجعت تعيد آية — كمّل قراية عادي';
      return;
    }

    // رجع كلمة أو اتنين لورا: المؤشر يرجع معاه، بشرطين — الكلمة اللي
    // المؤشر واقف عليها دلوقتي مالهاش دليل (هو مش بيقراها)، والكلمة اللي
    // رجع لها وراها ٣ كلمات ورا بعض فيها دليل. الشرطين بيمنعوا الرجوع
    // وأنا بيقرا قدام (المؤشر بيسيبق المطابقة بكلمة عادي).
    final back = result.cursorWord;
    if (back >= 0 &&
        back < cursor.value &&
        cursor.value - back <= 3 &&
        _heardRun(result, back, 3) &&
        !_heardAt(result, cursor.value)) {
      cursor.value = back;
      done.value = back;
      _clearError();
      _retryCount = 0;
      _stallChunks = 0;
      message.value = 'رجعت تعيد — كمّل قراية عادي';
      return;
    }

    // المؤشر ما بيعديش آخر كلمة فيها دليل إنه قالها، وما بيقفزش بعيد على
    // كلام ما اتسمعش في النص. المطابقة جواها ممكن تروح بعيد (تستعيد نفسها)،
    // بس المؤشر والكشف بيقفوا عند اللي اتقال فعلاً.
    // السكوت: المحرك نفسه بيقول إن الجزء مفيهوش كلام. مفيش تقدم ومفيش
    // حكم على أي كلمة — ده كان أكبر مصدر للتقدم من غير قراية.
    if (!speech) {
      _lastTarget = cursor.value;
      _lastRefused = true;
      _pendingTarget = -1;
      _stallChunks = 0;
      return;
    }

    // الموضع بقى بيتحدد من النص المتصل اللي المحرك كتبه، مش من وحدات متفرقة:
    // أطول مدى متصل من كلمات الصفحة موجود في النص بالترتيب، بشرط إنه واضح
    // (٣ كلمات على الأقل ونص المدى مطابق وفارق عن أقرب موضع تاني).
    // البسملة اللي قبل السورة خارج التتبع: بتتقال أو ما تتقالش، مش بتقدّم
    // المؤشر ومش بتتحسب. بتتشال من النص اللي بنطابقه، فما تلاقيش كلمات
    // الصفحة اللي بعديها.
    final track = trackTranscript(
      pageWords: _pageLetters(),
      transcript: _lettersOf(said),
      nearWord: cursor.value,
    );
    final textTarget = track != null && track.confident ? track.endWord : -1;
    final unitLimit = cursorLimit(
      cursorValue: cursor.value,
      cursorWord: result.cursorWord,
      aligned: result.words,
      stuckChunks: _stuckChunks,
    );
    // النص هو الحاكم: لو مش واضح، مفيش تقدم حتى لو المطابقة شافت حاجة.
    // نص المحرك على أجهزة المستخدم بيطلع فونيمات لاتينية مش كلمات عربية،
    // فمطابقة النص ما بتلاقيش حاجة. لو النص ما أكّدش موضع، بنمشي على دليل
    // الوحدات (مع التأكيد في جزئين وسقف ٤ كلمات) بدل ما نجمّد القراية.
    var byText = textTarget > cursor.value
        ? (textTarget < cursor.value + 4 ? textTarget : cursor.value + 4)
        : (unitLimit > cursor.value ? unitLimit : cursor.value);
    // المطابقة لازم تشوف دليل لحد الكلمة اللي بنروحها. من غير الشرط ده
    // المؤشر مشي على كلام عادي والمطابقة واقفة على أول كلمة (align=1 مع
    // exact=2 في لوج الجهاز).
    if (textTarget > cursor.value && unitLimit < byText) byText = unitLimit;
    final target = byText;
    _lastTarget = target;
    _lastRefused = false;
    _pendingTarget = target;
    final before = cursor.value;
    if (target > cursor.value) {
      // كل تقدم لازم يكون مسنود بوحدات اتسمعت صح. الرقم ده مش بيدقق أكتر
      // من كده لأن الجزء الواحد بيغطي كلمتين تلاتة بس: لو طلبنا ٣ وحدات
      // لكل كلمة، جزء صح ١٠٠٪ كان بيترفض، والكلمات اللي فيه ما تتسمعش
      // تاني، فالمؤشر كان بيقف للأبد. `cursorLimit` فوق هو اللي بيحكم
      // إن المدى نفسه اتسمع (كلمة ورا كلمة، بسقف كلمتين من غير دليل).
      // التقدم بيتأكد في جزئين ورا بعض: نفس الهدف في الجزء اللي فاته والجزء
      // الحالي. القراية الصح بتعيد نفس النتيجة، والكلام العادي بيلخبط الهدف
      // من جزء لجزء فما بيتأكدش. الشرط القديم (وحدات مطابقة في المدى)
      // كان بيرفض القراية الصح على أجهزة ثقتها واطية.
      // الكلمة اللي عليها خطأ (متقالتش أو مختلفة) ما يتعداهاش المؤشر أبدًا:
      // يفضل واقف عليها لحد ما تتقال. ده اللي كان بيخلي التطبيق «يكتب الآية
      // اللي تحت» وهو لسه في اللي فوق.
      final blocked = target < result.words.length &&
          result.words[target].flagged;
      // ممنوع أي تقدم من مطابقة أقل من ٣ وحدات حقيقية: ٢ مش كفاية (البسملة
      // وحدها كانت بتطابق وحدتين وبتقدّم المؤشر).
      final enough = result.exactUnits >= 3;
      if (!blocked && enough) {
        cursor.value = target;
        done.value = target;
        if (cursor.value > furthest.value) furthest.value = cursor.value;
        _stuckChunks = 0;
      } else {
        _lastRefused = true;
        _stuckChunks++;
      }
    } else {
      _stuckChunks++;
    }

    // قاعدة عدم التوقف: لو الكلام بيزيد والمؤشر واقف على نفس الكلمة،
    // بنتخطاها من غير حكم ونكمّل. المستخدم (١١ ديسمبر): «واقف ليه؟ بقرا
    // صح» — الوقوف للأبد أسوأ من أي إنذار كاذب.
    if (cursor.value > before) {
      _stallChunks = 0;
    } else if (heardGrew) {
      _stallChunks++;
    }
    if (_reciting(result) &&
        shouldForceSkip(stallChunks: _stallChunks, heardGrew: heardGrew)) {
      _stallChunks = 0;
      _clearError();
      _retryCount = 0;
      final next = cursor.value + 1;
      if (next < _recited.length) {
        cursor.value = next;
        done.value = next;
        if (next > furthest.value) furthest.value = next;
        message.value = 'تخطّينا كلمة ما اتطابقتش — كمّل قراية';
      }
    }

    // الكشف بيقف عند اللي اتسمع فعلاً: الكلمة اللي اتعدّت من غير ما تتسمع
    // ما تتكشفش، واللي قدام المؤشر ما تتكشفش مهما حصل.
    final reach = furthestReached(
      result: result,
      cursorValue: cursor.value,
      currentFurthest: furthest.value,
    );
    if (reach > furthest.value) furthest.value = reach;

    final open = errorPos.value;
    if (open != null) {
      _judgeOpenError(result, open,
          cursorValue: cursor.value, finalChunk: finalChunk);
      return;
    }

    // الكلمة اللي المسار عدّاها من غير ما تتسمع صح. آخر كلمة شغّالة ماتتحسبش
    // غير لما الجلسة تخلص، عشان مايتعلّمش على كلمة لسه بتتقال.
    final limit = finalChunk ? cursor.value : cursor.value - 1;
    for (final w in result.words) {
      if (w.word > limit) break;
      if (w.word < _base) continue;
      if (!w.flagged) continue;
      // تأكيد قبل الأحمر: نفس الكلمة لازم تتعلّم في جزئين ورا بعض، أو
      // يكون الشوط خلص (سكوت/نهاية) — جزء واحد مش كفاية.
      if (!_flagGate.confirm(w.word)) {
        // ما اتأكدتش: في جزء عادي بنستنى الجزء اللي بعده. في آخر جزء مفيش
        // جزء بعده، فالكلمة ما تحمرش — وبنكمّل باقي الكلمات وفحص الإتمام
        // بدل ما نرجع من غير فحص.
        if (!finalChunk) return;
        continue;
      }
      _onMistake(w);
      return;
    }

    _checkCompletion();
  }

  /// هل الجزء اللي اتسمع ده قراية فعلية؟
  ///
  /// الوحدات اللي الموديل سمعها بثقة لازم معظمها يتطابق مع النص. الكلام
  /// العادي (واتساب، نشرة، حد بيتكلم جانبه) بيرجّع وحدات كتير مش من النص،
  /// فالنسبة تنزل والمؤشر مايتحركش ولا كلمة.
  bool _reciting(AlignmentResult result) => result.exactUnits > 0;

  /// كلمات الصفحة بحروف متصلة من غير حركات، للمقارنة بالنص اللي اتسمع.
  List<String> _pageLetters() => [
        for (final w in _recited) _lettersOf(w.norm),
      ];

  /// نص المحرك أو كلمة صفحة في صورة حروف متصلة: الحركات والمسافات بتتشال،
  /// عشان المحرك بيكتب الحروف منفصلة بمسافات.
  String _lettersOf(String text) =>
      normalizeArabic(text).replaceAll(RegExp(r'\s+'), '');

  /// هل الكلمة [index] فيها دليل إنها اتسمعت؟
  bool _heardAt(AlignmentResult result, int index) =>
      index >= 0 && index < result.words.length && result.words[index].exact > 0;

  /// هل فيه [count] كلمات ورا بعض آخرهم [endWord] كل واحدة فيها دليل؟
  bool _heardRun(AlignmentResult result, int endWord, int count) {
    if (endWord < 0 || endWord >= result.words.length) return false;
    var run = 0;
    for (var w = endWord; w >= 0; w--) {
      if (!_heardAt(result, w)) break;
      run++;
      if (run >= count) return true;
    }
    return false;
  }

  /// الخطأ اللي مفتوح: بيتشال أول ما الكلمة تتقرأ صح، وبيتعدّ محاولة جديدة
  /// لو اتقرأت غلط تاني في جلسة جديدة.
  void _judgeOpenError(AlignmentResult result, int pos,
      {required int cursorValue, required bool finalChunk}) {
    if (pos >= result.words.length) return;
    // بنقيس على المؤشر اللي على الشاشة (المقصوص)، مش مؤشر المطابقة: مطابقة
    // جزء ممكن تعدّي بعيد، وما ينفعش نعلّم على كلمة هو ماوصللهاش.
    if (cursorValue < pos) return; // لسه مسمعناش الكلمة
    final judged = result.words[pos];
    // ما نمسحش الخطأ لمجرد إن الجزء اللي بعده ما علّمش على الكلمة: لازم
    // يكون فيه دليل إنه قالها (وحدات اتطابقت) أو الشوط خلص، وإلا الأحمر
    // كان بيتشال في نفس اللحظة قبل ما يسمع التصحيح.
    if (!judged.flagged && (judged.exact > 0 || finalChunk)) {
      _clearError();
      _retryCount = 0;
      // الكلمة اللي كان عليها الخطأ اتقرأت صح: المؤشر لازم يعدّيها. من غير
      // كده بيفضل واقف عليها والرسالة بتقول «صحيح! كمّل» — وهو بيقول الكلمة
      // صح تاني والمؤشر مايتحركش.
      final next = cursorAfterClearedError(
        cursorValue: cursor.value,
        pos: pos,
        wordCount: _recited.length,
      );
      if (next > cursor.value) {
        cursor.value = next;
        done.value = next;
        if (next > furthest.value) furthest.value = next;
        _lastTarget = next;
        _lastRefused = false;
      }
      message.value = 'صحيح! كمّل ✅';
      return;
    }
    if (cursorValue <= pos && !finalChunk) return;
    // لسه غلط
    _retryCount++;
    // مفيش تخطي تلقائي: بنمسكه على الكلمة لحد ما يقولها صح (وزرار التخطي
    // موجود لو هو متأكد إنه صح).
    //
    // مهم: `_takeOver` و`_replayPos` بيتظبطوا مرة واحدة لكل خطأ. لو كل
    // finalChunk بيعيدهم، اللوب بيقفل الجلسة ويفتح جديدة ويشغّل الصوت تاني
    // ورا بعض — وده اللي كان بيحصل (الخطأ بيتكرر ورا بعض).
    final alreadyOpen =
        _takeOver && (_replayPos == pos || _playedReplayPos == pos);
    message.value = _retryCount >= _maxRetries
        ? 'لسه مش مظبوطة.\n'
            'الكلمة الصحيحة: "$correctWordForError"\n\n'
            '${silent ? 'اقراها صح وكرّرها.' : 'اسمعها من القارئ وكرّرها.'}'
            ' لو متأكد إنك صح اضغط «تخطي».'
        : 'لسه مش مظبوطة.\n'
            'الكلمة الصحيحة: "$correctWordForError"\n\n'
            'أعد قراءة الكلمة من مكان الخطأ:';
    _takeOver = true;
    // نفس القاعدة: صوت التصحيح مرة واحدة لكل خطأ، مش مع كل محاولة.
    if (!silent && _replayPos != pos && _playedReplayPos != pos) {
      _replayPos = pos;
    }
    // لو كان متسجّل من قبل لنفس الكلمة، منعملش takeOver جديد —
    // كده الشوط ميفضلش يتقفل ويفتح كل شوية.
    if (alreadyOpen) _takeOver = false;
  }

  /// مشغّل الصوت المرجعي (نفس اللي التطبيق بيستخدمه للقراء).
  ReciterAudioController _player() =>
      Get.isRegistered<ReciterAudioController>()
          ? Get.find<ReciterAudioController>()
          : Get.put(ReciterAudioController());

  ReciterData _reciter() =>
      _player().currentReciter.value ??
      availableReciters.firstWhere(
        (r) => r.id == 'alafasy',
        orElse: () => availableReciters.first,
      );

  /// بيستنى لحد ما التشغيل يبدأ فعلاً وبعدين لحد ما يخلص.
  Future<void> _awaitPlayback(ReciterAudioController player) async {
    final start = DateTime.now();
    while (!player.isPlaying.value &&
        DateTime.now().difference(start) < const Duration(seconds: 3)) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    final playing = DateTime.now();
    while (player.isPlaying.value &&
        DateTime.now().difference(playing) < const Duration(seconds: 30)) {
      await Future.delayed(const Duration(milliseconds: 150));
    }
  }

  /// عدد كلمات الآية عندنا في الصفحة دي.
  int _wordCountInAyah(int surah, int ayah) => words
      .where((x) => x.surah == surah && x.ayah == ayah && x.text.isNotEmpty)
      .length;

  /// بيشغّل الكلمة الغلط لوحدها. لو تعذّر (مفيش نت، أو تقسيم الكلمات مختلف،
  /// أو الملف مش موجود) بيرجع false عشان نشغّل الآية كاملة بدالها.
  Future<bool> _playWordOnly(TasmeeWord w) async {
    if (w.wordIndex < 0) return false;
    final local = _wordCountInAyah(w.surah, w.ayah);
    if (local == 0) return false;
    final remote = await WordAudio.wordCount(w.surah, w.ayah);
    if (remote == null || remote != local) return false;
    final url = wordAudioUrl(w);
    if (!await WordAudio.exists(url)) return false;
    final player = _player();
    if (!await player.playUrl(url)) return false;
    await _awaitPlayback(player);
    return true;
  }

  /// رابط صوت الكلمة نفسها. رقم الكلمة في [TasmeeWord.wordIndex] بيبدأ من 1
  /// زي المصحف، وملفات Quran.com بنفس الترقيم — فبنمرّره زي ما هو.
  String wordAudioUrl(TasmeeWord w) =>
      WordAudio.urlForWord(w.surah, w.ayah, w.wordIndex);

  /// بيشغّل الآية اللي فيها الكلمة الغلط بصوت القارئ المختار، ويمنع فتح
  /// جلسات جديدة لحد ما الصوت يخلص (عشان المايك ما يسمعش القارئ).
  Future<void> _playCorrectAyah(int pos) async {
    if (silent) return;
    if (pos < 0 || pos >= _recited.length) return;
    if (_holdForAudio) return;
    final w = _recited[pos];
    _holdForAudio = true;
    try {
      // كل خطوة ليها سقف وقت: الصوت لو اتعلّق كان بيقفل المايك للأبد
      // والتسميع ما بيكملش.
      await _restorePlaybackSession()
          .timeout(const Duration(seconds: 2), onTimeout: () {});
      // الكلمة الغلط لوحدها هي الأصل — مفيش بديل: لو ملف الكلمة مش موجود
      // أو الشبكة ضعيفة، منسكتش ونكمّل على طول بدل ما نشغّل الآية كلها.
      // المستخدم طلب صراحة: التصحيح يكون الكلمة فقط، مش الشيخ بيقرأ الآية.
      final played = await _playWordOnly(w)
          .timeout(const Duration(seconds: 5), onTimeout: () => false);
      if (!played) audioUnavailable.value = true;
    } catch (_) {
      // مفيش نت أو مفيش ملف: بنكمل من غير الصوت.
    } finally {
      _holdForAudio = false;
    }
  }

  void _onMistake(AlignedWord w) {
    final pos = w.word;
    _retryCount = 0;
    errorPos.value = pos;
    cursor.value = pos;
    done.value = pos;
    heard.value = '';
    errorType.value =
        w.verdict == WordVerdict.notRecited ? 'not_recited' : 'wrong_word';
    errorHint.value = w.verdict == WordVerdict.notRecited
        ? 'الكلمة دي ما اتسمعتش'
        : 'راجع نطق الكلمة دي';
    message.value = silent
        ? 'خطأ ❌\n'
            'الكلمة الصحيحة: "$correctWordForError"\n\n'
            'اقراها تاني صح:'
        : 'خطأ ❌\n'
            'الكلمة الصحيحة: "$correctWordForError"\n\n'
            'اسمعها من القارئ وكرّرها:';
    _takeOver = true;
    // بنشغّل الصوت مرة واحدة بس لكل كلمة غلط: لو أعاد المحاولة (المستخدم
    // لسه بيقولها أو المايك سمع صدى)، منعيدش التشغيل — ده اللي كان
    // بيخلّي الكلمة تتكرر ورا بعض من غير ما يقف.
    if (!silent && _replayPos != pos && _playedReplayPos != pos) {
      _replayPos = pos;
    }
  }

  void _clearError() {
    _playedReplayPos = null;
    errorPos.value = null;
    errorType.value = null;
    errorHint.value = '';
    heard.value = '';
  }

  bool _checkCompletion() {
    if (_recited.isEmpty) return false;
    final judge = _judge;
    final last = _recited.length - 1;
    if (judge == null) return false;
    // لازم يكون اتطابق معظم وحدات الصفحة فعلاً، مش المؤشر بس وصل لآخرها.
    final enough = isPassageComplete(
      cursorWord: cursor.value,
      lastWord: last,
      exactUnits: _lastResult?.exactUnits ?? 0,
      totalUnits: judge.passage.units.length,
    );
    if (enough && errorPos.value == null) {
      stop();
      message.value = surah == null
          ? 'تم بحمد الله — أتممت تسميع الصفحة 🎉'
          : 'تم بحمد الله — أتممت تسميع الصفحة من السورة 🎉';
      passageDone.value = true;
      return true;
    }
    return false;
  }

  /// تخطي الكلمة الخاطئة والانتقال للكلمة التالية مباشرة
  /// السور اللي على الصفحة، بترتيب ظهورها، مع أول وآخر آية منها على الصفحة.
  List<({int surah, int first, int last})> get surahsOnPage {
    final out = <({int surah, int first, int last})>[];
    for (final w in words) {
      if (w.text.isEmpty) continue;
      if (surah != null && w.surah != surah) continue;
      if (out.isNotEmpty && out.last.surah == w.surah) {
        if (w.ayah > out.last.last) {
          out[out.length - 1] = (surah: w.surah, first: out.last.first, last: w.ayah);
        }
        continue;
      }
      out.add((surah: w.surah, first: w.ayah, last: w.ayah));
    }
    return out;
  }

  /// بيسمّع سورة كاملة (الآيات اللي منها على الصفحة) بالترتيب، ويقف عند آخر
  /// آية فيها — ما يكملش للسورة اللي بعدها على نفس الصفحة.
  Future<void> toggleSurahAudio(int surah) async {
    if (playingSurah.value == surah) {
      await stopSurahAudio();
      return;
    }
    await stopSurahAudio();
    final entry = surahsOnPage.where((e) => e.surah == surah).firstOrNull;
    if (entry == null) return;
    // الاستماع والمايك ما يشتغلوش مع بعض.
    if (_active || listening.value) stop();
    final player = _player();
    playingSurah.value = surah;
    _holdForAudio = true;
    try {
      for (var ayah = entry.first; ayah <= entry.last; ayah++) {
        if (playingSurah.value != surah) break;
        message.value = 'بنتسمّع سورة ${_surahName(surah)} — آية $ayah';
        await player.playAyah(surah, ayah, reciter: _reciter());
        await _awaitPlayback(player);
      }
    } catch (_) {
      // مفيش نت أو مفيش ملف: بنقف بهدوء.
    } finally {
      if (playingSurah.value == surah) playingSurah.value = null;
      _holdForAudio = false;
      message.value = '';
    }
  }

  Future<void> stopSurahAudio() async {
    playingSurah.value = null;
    _holdForAudio = false;
    if (Get.isRegistered<ReciterAudioController>()) {
      await Get.find<ReciterAudioController>().stop();
    }
  }

  String _surahName(int surah) => quran.getSurahNameArabic(surah);

  /// إعادة الآية اللي فيها الخطأ بصوت القارئ، براحته كل مرة.
  void replayErrorAyah() {
    if (silent) return;
    final pos = errorPos.value;
    if (pos == null) return;
    message.value = 'بسمّعك الآية تاني... كرّر بعدها';
    if (_active) {
      _replayPos = pos;
      _takeOver = true;
    } else {
      unawaited(_playCorrectAyah(pos));
    }
  }

  void stop() {
    _active = false;
    listening.value = false;
    _takeOver = true;
    final session = _session;
    if (session != null) {
      // اللوب هو اللي بيلغي. لو مالحقش، بنلغي هنا بعد لحظة.
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!_active && identical(_session, session)) {
          _session = null;
          _endTake(session);
        }
      });
    }
  }

  /// زرار المساعدة: بيكشف الآية اللي جاية (أو اللي هو واقف فيها) لما هو يدوس
  /// بس. ما بيكشفش حاجة لوحده أبداً، وما بيحرّكش المؤشر ولا بيعتبر الكلام
  /// ده تسميع — الكشف بس عشان يفتكر.
  void revealNextAyah() {
    if (_recited.isEmpty) return;
    final last = _recited.length - 1;
    var start = furthest.value + 1;
    if (start < 0) start = 0;
    if (start > last) {
      message.value = 'الصفحة كلها ظاهرة خلاص';
      return;
    }
    final surah = _recited[start].surah;
    final ayah = _recited[start].ayah;
    var end = start;
    while (end < last &&
        _recited[end + 1].surah == surah &&
        _recited[end + 1].ayah == ayah) {
      end++;
    }
    furthest.value = end;
    message.value = 'الآية $ayah ظاهرة دلوقتي — اقراها وكمّل';
  }

  void reset() {
    stop();
    cursor.value = 0;
    _stuckChunks = 0;
    _deafTakes = 0;
    done.value = 0;
    furthest.value = 0;
    _base = 0;
    _retryCount = 0;
    _clearError();
    message.value = '';
  }

  void dispose() {
    _active = false;
    listening.value = false;
    unawaited(stopSurahAudio());
    final session = _session;
    _session = null;
    _endTake(session);
    // المحرك بيفضل مفتوح للعملية كلها: قفله وفتحه تاني بيوقّع الـ SDK.
  }
}

/// أبعد كلمة تتكشف في الصفحة: آخر كلمة فيها وحدة اتسمعت فعلاً، وفي حدود
/// المؤشر. الكلمة اللي اتعدّت من غير ما تتسمع ما تتكشفش، واللي قدام المؤشر
/// ما تتكشفش برضه — التسميع اختبار.
int furthestReached({
  required AlignmentResult result,
  required int cursorValue,
  required int currentFurthest,
}) {
  // بنكشف من آخر كلمة اتكشفت، كلمة ورا كلمة، وبطّف عند أول كلمة من غير
  // دليل إنها اتسمعت. الكلمة اللي اتخطّاها المؤشر (في قفزة إنقاذ) ما
  // تتكشفش ولا تتعلّم عليها صح.
  final limit =
      cursorValue < result.words.length ? cursorValue : result.words.length - 1;
  var reach = currentFurthest;
  var gap = 0;
  for (var w = reach + 1; w <= limit; w++) {
    if (result.words[w].exact == 0) {
      gap++;
      if (gap > maxGapWords) break;
      continue;
    }
    gap = 0;
    reach = w;
  }
  return reach;
}

/// أقصى عدد كلمات ورا بعض من غير دليل بيعديها المؤشر والكشف. المحرك بيسقط
/// كلمات وظيفية كتير، والتوقف عند أول سقوط كان بيجمّد التسميع.
const int maxGapWords = 4;

/// أبعد كلمة يقدر المؤشر يوصلها من غير ما يسبق اللي اتقال فعلاً.
///
/// [cursorValue] مكان المؤشر دلوقتي، [cursorWord] حكم المطابقة، و[aligned]
/// كلمات المطابقة. المؤشر ما بيعديش آخر كلمة فيها وحدات اتسمعت، وما بيقفزش
/// على كلام ما اتسمعش في النص: لو الدليل في المدى قليل، بيقف عند آخر كلمة
/// ورا بعضها فيها دليل (الكلمة اللي اتخطّاها بتتعلّم لوحدها).
/// المؤشر بعد ما كلمة كان عليها خطأ تتقرأ صح: لازم يعدّيها، وإلا بيفضل
/// واقف عليها والرسالة بتقول «صحيح! كمّل». ما بيرجعش لورا ولا بيعدّي آخر
/// كلمة في الصفحة.
int cursorAfterClearedError({
  required int cursorValue,
  required int pos,
  required int wordCount,
}) {
  if (pos < cursorValue) return cursorValue;
  if (pos >= wordCount) return cursorValue;
  return pos + 1;
}

/// أقصى عدد أجزاء يفضل فيها المؤشر واقف على نفس الكلمة والكلام بيزيد.
/// بعدها بنتخطاها من غير حكم: الوقوف للأبد أسوأ من أي إنذار كاذب.
const int maxStallChunks = 6;

/// هل نتخطى الكلمة اللي المؤشر واقف عليها؟ لازم يكون الكلام زاد فعلاً
/// (مش سكوت) والمؤشر قعد [maxStallChunks] أجزاء من غير ما يتحرك.
bool shouldForceSkip({required int stallChunks, required bool heardGrew}) =>
    heardGrew && stallChunks >= maxStallChunks;

/// هل نتقدم للهدف ده؟ لازم يكون هو نفسه هدف الجزء اللي فات (أو أقل).
///
/// القراية الصح بترجّع نفس الهدف في أجزاء ورا بعض، والكلام العادي/الضوضاء
/// بيلخبط الهدف من جزء لجزء (مطابقة عابرة هنا وهناك). الشرط ده بيمنع النطة
/// اللي كانت بتحصل من تطابق عابر واحد.
bool shouldCommitAdvance({required int pendingTarget, required int target}) =>
    pendingTarget >= 0 && target >= pendingTarget;

/// هل الجزء فيه صوت فعلاً؟ بيتقاس من إطارات الموديل: نسبة الإطارات اللي
/// أعلى احتمال فيها توكن الفراغ. السكوت الحقيقي بيطلع فيها ~١٠٠٪ فراغ،
/// والكلام (حتى لو مش قرآن) بينزّل النسبة.
///
/// ده مش علم [TajweedChunk.speech] — العلم ده مش موثوق (بيقول true على
/// سكوت في لوجات الجهاز)، والنسبة دي مقاسة على إطارات الجزء نفسه.
bool chunkHasSound({
  required List<TajweedFrame> frames,
  required int firstFrame,
  required int frameCount,
}) {
  if (frames.isEmpty || frameCount <= 0) return true;
  final from = firstFrame.clamp(0, frames.length);
  final to = (firstFrame + frameCount).clamp(0, frames.length);
  if (to <= from) return true;
  var blanks = 0;
  for (var i = from; i < to; i++) {
    if (frames[i].top == 0) blanks++;
  }
  return blanks * 10 < (to - from) * 9;
}

/// هل الجزء اللي اتسمع ده قراية فعلية مش صوت عادي؟
///
/// الدليل هو الوحدات اللي طابقت النص بالظبط (بتكلفة صفر) — مش الثقة. الثقة
/// على أجهزة المستخدم بتنزل مع إن القراية صح، فلو شرطنا ثقة عالية المؤشر
/// بيجمّد. اللي بيفرّق القراية عن الكلام العادي إن القراية بترجّع وحدات
/// مطابقة للنص بالترتيب، والكلام العادي بيرجّع وحدات مش من النص (المطابقة
/// بتقبلها بتكلفة، مش بتطابق).
bool isRecitationChunk({
  required int heardUnits,
  required int exactUnits,
}) {
  if (heardUnits <= 0) return false;
  if (exactUnits <= 0) return false;
  // جزء قصير: وحدة مطابقة واحدة كفاية.
  if (heardUnits < 4) return true;
  return exactUnits * 2 >= heardUnits;
}

int cursorLimit({
  required int cursorValue,
  required int cursorWord,
  required List<AlignedWord> aligned,
  int stuckChunks = 0,
}) {
  var lastHeard = -1;
  for (final w in aligned) {
    if (w.exact > 0 && w.word > lastHeard) lastHeard = w.word;
  }
  if (lastHeard < 0) return cursorValue;
  var target = cursorWord < lastHeard ? cursorWord : lastHeard;
  if (target <= cursorValue) return cursorValue;
  if (target >= aligned.length) target = aligned.length - 1;

  ({int units, int exact, int words}) range(int from, int to) {
    var units = 0;
    var exact = 0;
    var words = 0;
    for (var w = from; w <= to && w < aligned.length; w++) {
      units += aligned[w].units;
      if (aligned[w].exact > 0) {
        exact += aligned[w].exact;
        words++;
      }
    }
    return (units: units, exact: exact, words: words);
  }

  // سقف الحركة: ما يقفزش في جزء واحد أكتر من اللي الوحدات المسموعة بتحمله.
  // كل كلمة ≈ 3 وحدات، و4 كلمات سماح لأن أول جزء بيقطع الكلمة اللي بيقولها.
  // من غير السقف ده، مطابقة بعيدة (كلمة مكرّرة أو صوت مش واضح) تقدر تنطّ
  // المؤشر لآخر الصفحة في جزء واحد، فتتكتب الصفحة كلها.
  final wide = range(cursorValue + 1, target);
  final cap = 3 + wide.exact ~/ 3;
  if (target - cursorValue > cap) target = cursorValue + cap;
  final advance = target - cursorValue;
  if (advance <= 0) return cursorValue;

  // المؤشر ما بيمشيش غير على كلام اتسمع: بنمشي كلمة كلمة على اللي فيها
  // وحدات مسموعة، وبنقف عند أول كلمة من غير دليل (سقف كلمتين، عشان الكلمة
  // اللي الموديل سمعها ناقصة ما تجمّدش المؤشر).
  // قبل كده كان مسموح يقفز على المدى كله لو تلتمين وحداته اتسمعت، فمطابقة
  // بعيدة (آية مكررة زي «فبأي آلاء ربكما تكذبان») كانت بتعدّي آيات كاملة
  // هو ما قرأهاش.
  // المحرك بيسقط كلمات وظيفية كتير (مِن، ما، ثم...)، فلو وقفنا عند أول
  // كلمة من غير دليل المؤشر بيقف خلاص والقارئ بيقرا ومافيش حاجة بتتكتب.
  // بنعدي لحد [maxGapWords] كلمات ورا بعض من غير دليل، وأول ما نلاقي دليل
  // بنكمّل منه. المتخطّي ما بيتعلّمش (مش أحمر ولا صح).
  const maxGapWords = 4;
  var reach = cursorValue;
  var gap = 0;
  for (var w = cursorValue + 1; w <= target && w < aligned.length; w++) {
    if (aligned[w].exact == 0) {
      gap++;
      if (gap > maxGapWords) break;
      continue;
    }
    gap = 0;
    reach = w;
  }
  return reach;
}
