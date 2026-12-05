import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../data/quran_database_service.dart';
import '../data/quran_text.dart';
import 'tasmee_matcher_v2.dart';

/// كلمة في صفحة التسميع، مربوطة بكلمة الرسم العثماني اللي بتتقارن بيها.
class TasmeeWord {
  final int surah;
  final int ayah;
  final int wordIndex;
  final bool isEnd; // علامة نهاية الآية
  final String norm; // الكلمة المطبّعة
  final String text; // النص الأصلي للكلمة بالعثماني
  int matchIndex = -1; // ترتيبها في قائمة المقارنة
  TasmeeWord(this.surah, this.ayah, this.wordIndex, this.isEnd, this.norm, {this.text = ''});
}

class TasmeeController {
  final int pageNumber;
  TasmeeController(this.pageNumber);

  final stt.SpeechToText _speech = stt.SpeechToText();

  /// All words on the page in order, including ayah-end markers.
  final List<TasmeeWord> words = [];
  final Map<int, int> _lastMatchOfAyah = {};
  final List<String> _expected = [];

  /// Smart matcher engine with backtracking support.
  SmartTasmeeMatcher? _matcher;

  /// Live cursor: current word index user is at.
  final cursor = 0.obs;

  /// Words successfully recited (for display).
  final done = 0.obs;

  /// Error state.
  final errorPos = RxnInt();
  final heard = ''.obs;
  final errorType = RxnString(); // 'wrong_word', 'madd_long', etc.
  final errorHint = ''.obs;

  final listening = false.obs;
  final loading = true.obs;
  final message = ''.obs;

  bool _active = false;
  String? _localeId;
  int _retryCount = 0;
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
    final lines = await QuranDatabaseService.getPageLines(pageNumber);
    final uthmani = _uthmaniByAyah();
    words.clear();
    _expected.clear();
    _lastMatchOfAyah.clear();

    // Build ayah boundaries for matcher
    final ayahBounds = <String, (int, int)>{};
    var currentAyahKey = '';
    var ayahStart = 0;

    for (final line in lines) {
      for (final w in line.words) {
        final list = uthmani['${w.surah}:${w.ayah}'] ?? const <String>[];
        final isEnd = w.wordIndex > list.length;
        final originalText = isEnd
            ? ''
            : (w.wordIndex <= list.length ? list[w.wordIndex - 1] : w.text);
        final norm = isEnd ? '' : normalizeArabic(originalText);
        final tw = TasmeeWord(w.surah, w.ayah, w.wordIndex, isEnd, norm,
            text: originalText);

        if (!isEnd && norm.isNotEmpty) {
          final ayahKey = '${w.surah}:${w.ayah}';
          if (currentAyahKey != ayahKey) {
            // Finalize previous ayah bound
            if (currentAyahKey.isNotEmpty) {
              ayahBounds[currentAyahKey] = (ayahStart, _expected.length - 1);
            }
            currentAyahKey = ayahKey;
            ayahStart = _expected.length;
          }

          tw.matchIndex = _expected.length;
          _expected.add(norm);
          _lastMatchOfAyah[w.surah * 1000 + w.ayah] = tw.matchIndex;
        }
        words.add(tw);
      }
    }

    // Finalize last ayah bound
    if (currentAyahKey.isNotEmpty && _expected.isNotEmpty) {
      ayahBounds[currentAyahKey] = (ayahStart, _expected.length - 1);
    }

    // Initialize matcher
    _matcher = SmartTasmeeMatcher(_expected, ayahBounds);

    loading.value = false;
  }

  // ─── شكل الكلمة ───────────────────────────────────────────────────────────

  /// Styling for a word: transparent (not reached), normal (done), cursor (current),
  /// red (error), or green (just corrected).
  TextStyle? styleFor(int surah, int ayah, int wordIndex, bool isDark) {
    if (loading.value) return null;

    // Find the word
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
        backgroundColor: Color(0xFFE53935),
        fontWeight: FontWeight.bold,
      );
    }

    // Cursor word: underline + slightly bold
    if (w.matchIndex == cursor.value) {
      return TextStyle(
        color: normal,
        decoration: TextDecoration.underline,
        decorationColor: const Color(0xFF4CAF50),
        decorationThickness: 2.5,
        fontWeight: FontWeight.w600,
      );
    }

    // Done words: normal
    if (w.matchIndex < cursor.value) {
      return TextStyle(color: normal);
    }

    // Not yet reached: transparent (hidden)
    return const TextStyle(
      color: Colors.transparent,
      decoration: TextDecoration.none,
    );
  }

  String get correctWordForError {
    if (errorPos.value == null) return '';
    final w = words.firstWhereOrNull((x) => x.matchIndex == errorPos.value);
    return w?.text ?? '';
  }

  /// الكلمة الصحيحة المتوقعة عند الخطأ
  String get expectedWordAtError {
    if (errorPos.value == null || errorPos.value! >= _expected.length) return '';
    return _expected[errorPos.value!];
  }

  // ─── التعرف الصوتي ────────────────────────────────────────────────────────

  Future<void> start() async {
    if (loading.value) return;
    message.value = '';
    errorPos.value = null;
    heard.value = '';
    errorHint.value = '';

    try {
      final status = await Permission.microphone.request();
      if (status.isPermanentlyDenied) {
        message.value = 'تم رفض إذن المايك. يرجى تفعيله من إعدادات التطبيق.';
        openAppSettings();
        return;
      }
      if (!status.isGranted) {
        message.value = 'يرجى إعطاء صلاحية الميكروفون لبدء التسميع.';
        listening.value = false;
        return;
      }

      final ok = await _speech.initialize(
        onStatus: _onStatus,
        onError: (e) {
          if (e.errorMsg == 'error_no_match' || e.errorMsg == 'error_speech_timeout') return;
          message.value = 'تنبيه التعرف الصوتي: ${e.errorMsg}';
        },
      );
      if (!ok) {
        message.value = 'خدمة التعرف على الصوت غير مفعّلة في الجهاز حالياً.';
        listening.value = false;
        return;
      }

      final locales = await _speech.locales();
      for (final l in locales) {
        final id = l.localeId.toLowerCase();
        if (id == 'ar_sa' || id == 'ar-sa') {
          _localeId = l.localeId;
          break;
        }
      }
      _localeId ??= locales
          .map((l) => l.localeId)
          .firstWhere((id) => id.toLowerCase().startsWith('ar'), orElse: () => 'ar_SA');

      _active = true;
      listening.value = true;
      message.value = 'جاري الاستماع... اقرأ الآن';
      await _listen();
    } catch (e) {
      message.value = 'حدث خطأ أثناء تشغيل الميكروفون: $e';
      listening.value = false;
    }
  }

  // ─── جلسة الاستماع ────────────────────────────────────────────────────────
  //
  // speech_to_text بيرجّع النص الكامل للجلسة الحالية في كل نتيجة (مش الكلمات
  // الجديدة بس). عشان كده بنحفظ مكان المؤشر لما الجلسة بدأت (_base) ونطابق
  // النص كله من عنده كل مرة. لما الجلسة تخلص أو نعيد تشغيلها، النص بيبدأ من
  // الأول و_base بياخد قيمة المؤشر الحالية.

  int _base = 0;
  int? _lockedStart;
  bool _ignoreResults = false;
  bool _restarting = false;

  Future<void> _listen() async {
    _base = cursor.value;
    _lockedStart = null;
    _ignoreResults = false;
    await _speech.listen(
      onResult: _onResult,
      localeId: _localeId,
      listenFor: const Duration(minutes: 10),
      pauseFor: const Duration(seconds: 12),
      listenOptions: stt.SpeechListenOptions(
        partialResults: true,
        listenMode: stt.ListenMode.dictation,
        cancelOnError: false,
      ),
    );
  }

  /// يقفل الجلسة الحالية ويبدأ واحدة جديدة من مكان المؤشر الحالي،
  /// عشان النص القديم مايتطابقش تاني.
  Future<void> _restartSession() async {
    if (_restarting) return;
    _restarting = true;
    _ignoreResults = true;
    await _speech.stop();
    await Future.delayed(const Duration(milliseconds: 300));
    _restarting = false;
    if (_active && !_speech.isListening) await _listen();
  }

  void _onStatus(String status) {
    if (_active && !_restarting && (status == 'done' || status == 'notListening')) {
      _ignoreResults = true;
      Future.delayed(const Duration(milliseconds: 250), () {
        if (_active && !_restarting && !_speech.isListening) _listen();
      });
    }
  }

  void _onResult(dynamic result) {
    if (_matcher == null || _ignoreResults || !_active) return;

    final text = (result.recognizedWords as String?) ?? '';
    final isFinal = result.finalResult as bool;

    final spoken =
        normalizeArabic(text).split(' ').where((w) => w.isNotEmpty).toList();
    if (spoken.isEmpty) return;

    if (errorPos.value != null) {
      _handleErrorRetry(spoken, isFinal);
      return;
    }

    final r = _matcher!.align(
      base: _base,
      spoken: spoken,
      isFinal: isFinal,
      lockedStart: _lockedStart,
    );

    // أول ما الجلسة تطابق كلمة، نثبّت نقطة البداية عشان ماتتغيرش مع كل نتيجة جزئية.
    if (r.cursor > r.start) {
      if (_lockedStart == null && r.start < _base) {
        message.value = 'تم الرجوع للمراجعة';
        Future.delayed(const Duration(milliseconds: 1200), () {
          if (message.value == 'تم الرجوع للمراجعة') message.value = '';
        });
      }
      _lockedStart = r.start;
    }

    // المؤشر بيتحرك لقدام بس، إلا لو المستخدم رجع يراجع فعلاً.
    if (r.cursor != cursor.value && (r.cursor > cursor.value || _lockedStart != null)) {
      cursor.value = r.cursor;
      done.value = r.cursor;
    }

    if (r.hasError) {
      _onMistake(r.errorIndex!, r.errorHeard ?? '', r.errorDiagnosis);
      return;
    }

    if (isFinal) {
      // الجلسة دي خلصت، الجلسة الجاية تبدأ من المؤشر.
      _ignoreResults = true;
    }

    _checkCompletion();
  }

  void _handleErrorRetry(List<String> spoken, bool isFinal) {
    final pos = errorPos.value!;
    if (pos >= _expected.length) return;

    // الجلسة اتعادت من مكان الخطأ، فالنص كله لازم يبدأ بالكلمة الصحيحة.
    final r = _matcher!.align(
      base: pos,
      spoken: spoken,
      isFinal: isFinal,
      lockedStart: pos,
    );

    if (r.cursor > pos) {
      _retryCount = 0;
      _clearError();
      message.value = 'صحيح! كمّل ✅';
      Future.delayed(const Duration(milliseconds: 1200), () {
        if (message.value == 'صحيح! كمّل ✅') message.value = '';
      });
      _base = pos;
      _lockedStart = pos;
      cursor.value = r.cursor;
      done.value = r.cursor;

      if (r.hasError) {
        _onMistake(r.errorIndex!, r.errorHeard ?? '', r.errorDiagnosis);
        return;
      }
      if (isFinal) _ignoreResults = true;
      _checkCompletion();
      return;
    }

    // لسه مانطقش الكلمة صح. نستنى النتيجة النهائية قبل ما نحسبها محاولة.
    if (!isFinal) return;

    final expectedWord = correctWordForError;
    _retryCount++;
    if (_retryCount >= _maxRetries) {
      _retryCount = 0;
      _clearError();
      cursor.value = pos + 1;
      done.value = pos + 1;
      message.value = 'الكلمة الصحيحة: "$expectedWord"\nتم التخطي، كمّل من الكلمة اللي بعدها';
      if (!_checkCompletion()) _restartSession();
    } else {
      heard.value = spoken.first;
      message.value =
          'غير صحيح. محاولة ${_retryCount + 1}/$_maxRetries\nالكلمة الصحيحة: "$expectedWord"';
      _restartSession();
    }
  }

  void _onMistake(int pos, String heardWord, PronunciationDiagnosis? diagnosis) {
    errorPos.value = pos;
    cursor.value = pos;
    done.value = pos;
    heard.value = heardWord;
    errorType.value = diagnosis?.errorType;
    errorHint.value = diagnosis?.hint ?? '';
    _retryCount = 0;

    var errorMsg = 'خطأ! ❌\n'
        'الكلمة الصحيحة: "$correctWordForError"\n'
        'المسموع: "$heardWord"';
    if (diagnosis?.hint != null && diagnosis!.hint!.isNotEmpty) {
      errorMsg += '\n\n💡 ${diagnosis.hint}';
    }
    errorMsg += '\n\nأعد قراءة الكلمة من مكان الخطأ:';
    message.value = errorMsg;

    // المايك يفضل شغال، بس نبدأ جلسة جديدة عشان نسمع التصحيح لوحده.
    _restartSession();
  }

  void _clearError() {
    errorPos.value = null;
    errorType.value = null;
    heard.value = '';
    errorHint.value = '';
  }

  bool _checkCompletion() {
    if (cursor.value >= _expected.length && _expected.isNotEmpty) {
      stop();
      message.value = 'ما شاء الله، أتممت تسميع الصفحة بنجاح 🎉';
      return true;
    }
    return false;
  }

  /// تخطي الكلمة الخاطئة والانتقال للكلمة التالية مباشرة
  void skipMistake() {
    if (errorPos.value == null) return;
    final next = errorPos.value! + 1;
    _clearError();
    message.value = '';
    _retryCount = 0;
    cursor.value = next;
    done.value = next;
    if (_checkCompletion()) return;
    if (_active) {
      _restartSession();
    } else {
      start();
    }
  }

  void stop() {
    _active = false;
    listening.value = false;
    _ignoreResults = true;
    _speech.stop();
  }

  void reset() {
    stop();
    cursor.value = 0;
    done.value = 0;
    _base = 0;
    _lockedStart = null;
    _retryCount = 0;
    _clearError();
    message.value = '';
  }

  void dispose() {
    _active = false;
    _speech.cancel();
  }
}
