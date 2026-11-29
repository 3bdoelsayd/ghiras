import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../data/quran_database_service.dart';
import '../data/quran_text.dart';
import 'quran_audio_controller.dart';
import 'tasmee_matcher.dart';

/// كلمة في صفحة التسميع، مربوطة بكلمة الرسم العثماني اللي بتتقارن بيها.
class TasmeeWord {
  final int surah;
  final int ayah;
  final int wordIndex;
  final bool isEnd; // علامة نهاية الآية
  final String norm; // الكلمة المطبّعة (فاضية لعلامة النهاية)
  int matchIndex = -1; // ترتيبها في قائمة المقارنة، -1 لعلامة النهاية
  TasmeeWord(this.surah, this.ayah, this.wordIndex, this.isEnd, this.norm);
}

class TasmeeController {
  final int pageNumber;
  TasmeeController(this.pageNumber);

  final stt.SpeechToText _speech = stt.SpeechToText();

  /// كل كلمات الصفحة بالترتيب، بما فيها علامات نهاية الآيات.
  final List<TasmeeWord> words = [];
  final Map<int, int> _lastMatchOfAyah = {}; // ayah-key -> آخر matchIndex
  final List<String> _expected = [];

  final done = 0.obs;
  final errorPos = RxnInt();
  final heard = ''.obs;
  final listening = false.obs;
  final loading = true.obs;
  final message = ''.obs;

  bool _active = false;
  int _base = 0; // كلمات اتثبتت في جلسات سابقة
  String? _localeId;
  Worker? _audioWorker;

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

    for (final line in lines) {
      for (final w in line.words) {
        final list = uthmani['${w.surah}:${w.ayah}'] ?? const <String>[];
        // كلمة رقم i في قاعدة البيانات = كلمة رقم i في النص العثماني،
        // وبعدها علامة نهاية الآية (رقم = عدد الكلمات + 1).
        final isEnd = w.wordIndex > list.length;
        final norm = isEnd ? '' : normalizeArabic(list[w.wordIndex - 1]);
        final tw = TasmeeWord(w.surah, w.ayah, w.wordIndex, isEnd, norm);
        if (!isEnd && norm.isNotEmpty) {
          tw.matchIndex = _expected.length;
          _expected.add(norm);
          _lastMatchOfAyah[w.surah * 1000 + w.ayah] = tw.matchIndex;
        }
        words.add(tw);
      }
    }
    loading.value = false;
  }

  // ─── شكل الكلمة ───────────────────────────────────────────────────────────

  /// يرجّع ستايل الكلمة حسب حالة التسميع: مخفية، ظاهرة، أو غلط بالأحمر.
  /// لازم يتنادى جوه Obx عشان يتحدّث مع التسميع.
  TextStyle? styleFor(int surah, int ayah, int wordIndex, bool isDark) {
    if (loading.value) return null;
    final d = done.value;
    final e = errorPos.value;
    TasmeeWord? w;
    for (final x in words) {
      if (x.surah == surah && x.ayah == ayah && x.wordIndex == wordIndex) {
        w = x;
        break;
      }
    }
    if (w == null) return null;

    final normal = isDark ? Colors.white : Colors.black;
    if (w.isEnd) {
      final last = _lastMatchOfAyah[surah * 1000 + ayah];
      final shown = last != null && d > last;
      return TextStyle(color: shown ? normal : Colors.transparent);
    }
    if (w.matchIndex < 0) return TextStyle(color: normal);
    if (e != null && w.matchIndex == e) {
      return const TextStyle(
        color: Colors.white,
        backgroundColor: Color(0xFFE53935),
      );
    }
    if (w.matchIndex < d) return TextStyle(color: normal);
    return TextStyle(
      color: Colors.transparent,
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dotted,
      decorationColor: isDark ? Colors.white38 : Colors.black38,
    );
  }

  // ─── المايك ───────────────────────────────────────────────────────────────

  Future<void> start() async {
    if (loading.value) return;
    message.value = '';
    done.value = 0;
    errorPos.value = null;
    heard.value = '';
    _base = 0;

    final ok = await _speech.initialize(
      onStatus: _onStatus,
      onError: (e) {
        if (e.errorMsg == 'error_no_match' || e.errorMsg == 'error_speech_timeout') return;
        message.value = 'خطأ في التعرف على الصوت: ${e.errorMsg}';
      },
    );
    if (!ok) {
      message.value = 'المايك أو خدمة التعرف على الصوت مش متاحة. اتأكد من إذن المايك.';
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
    await _listen();
  }

  Future<void> _listen() async {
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

  void _onStatus(String status) {
    // المحرك بيقفل نفسه بعد أي وقفة. لو لسه بنسمّع نكمّل من آخر كلمة اتثبتت.
    if (_active && (status == 'done' || status == 'notListening')) {
      _base = done.value;
      Future.delayed(const Duration(milliseconds: 250), () {
        if (_active && !_speech.isListening) _listen();
      });
    }
  }

  void _onResult(dynamic result) {
    final text = (result.recognizedWords as String?) ?? '';
    final isFinal = result.finalResult as bool;
    final spoken = normalizeArabic(text).split(' ').where((w) => w.isNotEmpty).toList();
    if (spoken.isEmpty) return;

    final remaining = _expected.sublist(_base);
    final strict = isFinal ? spoken : spoken.sublist(0, spoken.length - 1);
    final tentative = isFinal ? <String>[] : spoken.sublist(spoken.length - 1);
    final r = evaluateRecitation(remaining, strict, tentative);

    done.value = _base + r.done;
    if (r.errorPos != null) {
      _onMistake(_base + r.errorPos!, r.heard);
    } else if (done.value >= _expected.length && _expected.isNotEmpty) {
      stop();
      message.value = 'ما شاء الله، خلّصت الصفحة.';
    }
  }

  void _onMistake(int pos, String heardWord) {
    errorPos.value = pos;
    heard.value = heardWord;
    stop();
    message.value = 'غلط في الكلمة المعلّمة بالأحمر. اسمع التصحيح.';
    final w = words.firstWhere((x) => x.matchIndex == pos);
    playCorrection(w.surah, w.ayah);
  }

  /// يشغّل الآية بصوت القارئ المختار في التطبيق ويقف بعد ما تخلص.
  Future<void> playCorrection(int surah, int ayah) async {
    if (!Get.isRegistered<QuranAudioController>()) return;
    final audio = Get.find<QuranAudioController>();
    _audioWorker?.dispose();
    await audio.playAyah(surah, ayah);
    _audioWorker = ever<int>(audio.currentAyah, (a) {
      if (a != ayah) {
        if (audio.isPlaying.value) audio.togglePlay();
        _audioWorker?.dispose();
        _audioWorker = null;
      }
    });
  }

  void stop() {
    _active = false;
    listening.value = false;
    _speech.stop();
  }

  void reset() {
    stop();
    done.value = 0;
    errorPos.value = null;
    heard.value = '';
    message.value = '';
    _base = 0;
  }

  void dispose() {
    _active = false;
    _audioWorker?.dispose();
    _speech.cancel();
  }
}
