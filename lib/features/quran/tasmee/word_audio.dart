import 'dart:convert';
import 'dart:io';

/// صوت كلمة واحدة من Quran.com: ملف MP3 مستقل لكل كلمة، من نفس التسجيل اللي
/// Quran.com بتستخدمه كلمة بكلمة (تلاوة العفاسي).
///
/// قبل ما نشغّل ملف كلمة، بنتأكد إن عدد كلمات الآية عند Quran.com هو نفسه عندنا،
/// لأن تقسيم مختلف معناه إننا هنشغّل صوت كلمة تانية — وفي الحالة دي بنرجع للآية
/// كاملة بدل ما نشغّل حاجة غلط.
class WordAudio {
  static const _audioBase = 'https://audio.qurancdn.com/wbw';
  static const _apiBase = 'https://api.quran.com/api/v4';

  static final Map<String, int?> _counts = {};
  static final Map<String, bool> _exists = {};

  /// رابط صوت الكلمة [wordNumber] — رقمها في الآية زي ما هو في المصحف، يبدأ
  /// من 1. ملفات Quran.com بنفس الترقيم، فمافيش أي زيادة أو نقص هنا: تمرير رقم
  /// الكلمة زي ما هو. (لو حد مرّر رقم من صفر هنا، الصوت هيبقى للكلمة اللي بعدها.)
  static String urlForWord(int surah, int ayah, int wordNumber) =>
      '$_audioBase/${_p(surah)}_${_p(ayah)}_${_p(wordNumber)}.mp3';

  static String _p(int n) => n.toString().padLeft(3, '0');

  /// عدد كلمات الآية عند Quran.com من غير علامة نهاية الآية، أو null لو مفيش
  /// اتصال. الفشل مش بيتكاش، عشان نحاول تاني بعدين.
  static Future<int?> wordCount(int surah, int ayah) async {
    final key = '$surah:$ayah';
    if (_counts.containsKey(key)) return _counts[key];
    final json = await _getJson('$_apiBase/verses/by_key/$key?words=true');
    final words = ((json?['verse'] as Map?)?['words'] as List?) ?? const [];
    if (words.isEmpty) return null;
    final count =
        words.where((w) => (w as Map)['char_type_name'] != 'end').length;
    _counts[key] = count;
    return count;
  }

  /// هل الملف موجود فعلاً؟ (بنكاش اللي اتأكد بس.)
  static Future<bool> exists(String url) async {
    final cached = _exists[url];
    if (cached != null) return cached;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.rangeHeader, 'bytes=0-1000');
      final response = await request.close().timeout(const Duration(seconds: 8));
      final ok = response.statusCode == 200 || response.statusCode == 206;
      await response.drain<void>();
      if (ok) _exists[url] = true;
      return ok;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  static Future<Map<String, dynamic>?> _getJson(String url) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final request = await client.getUrl(Uri.parse(url));
      final response = await request.close().timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return null;
      final body = await response.transform(utf8.decoder).join();
      return jsonDecode(body) as Map<String, dynamic>;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
