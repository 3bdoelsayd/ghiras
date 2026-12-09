import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:quranlab_tajweedformer/quranlab_tajweedformer.dart';

/// The one place that talks to Quran Lab's TajweedFormer SDK.
///
/// The key comes, in this order, from a key passed to the constructor (tests),
/// the build (`--dart-define=QURANLAB_KEY=qlk_v1_...`), the bundled asset
/// `assets/secrets/quranlab.json`, or `QuranLabService.keyOverride` (a settings
/// value left on a device by an older build). It is an apps key made for
/// `com.ghiras.app`, so it only works inside this app.
///
/// The asset is the no-command route: a file dropped in that folder is bundled
/// at build time, so a plain Run carries the key without touching any setting.
/// The file is gitignored; only the empty placeholder is committed.
///
/// With no key the page still opens and reads; it just does not listen.
///
/// The client and the model are process-wide on purpose: the SDK expects one
/// client per process and a model that stays open. Closing them when a page is
/// left and opening them again on the next visit is what crashes the engine.
class QuranLabService {
  QuranLabService({String? key}) : _explicitKey = key;

  final String? _explicitKey;

  /// المفتاح الممرّر في البناء (`--dart-define=QURANLAB_KEY=...`)، لو موجود
  /// بيكسب على المفتاح المحفوظ في التطبيق.
  static const String buildKey = String.fromEnvironment('QURANLAB_KEY');

  /// مسار ملف المفتاح اللي بيتحط في `assets/secrets/` (متجاهَل في git).
  static const String assetKeyPath = 'assets/secrets/quranlab.json';

  /// المفتاح اللي اتقرا من الملف اللي جوه الحزمة. فاضي لو الملف مش موجود.
  static String assetKey = '';

  /// بيقرا المفتاح من الـ asset مرة واحدة عند بدء التطبيق.
  ///
  /// آمن تماماً لو الملف مش موجود أو فاضي أو مش صالح: بيرجّع '' وما بيرميش.
  /// محتوى المفتاح ما بيتطبعش في اللوج في أي حالة.
  static Future<String> loadBundledKey({AssetBundle? bundle}) async {
    try {
      final raw = await (bundle ?? rootBundle).loadString(assetKeyPath);
      assetKey = parseKeyAsset(raw);
    } catch (_) {
      assetKey = '';
    }
    return assetKey;
  }

  /// بيطلّع المفتاح من نص الملف: JSON فيه `QURANLAB_KEY` أو `key`، أو توكن
  /// خام لو الملف نص عادي. أي حاجة تانية بترجّع ''.
  static String parseKeyAsset(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return '';
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        for (final name in const ['QURANLAB_KEY', 'key']) {
          final value = decoded[name];
          if (value is String && value.trim().isNotEmpty) return value.trim();
        }
        return '';
      }
      if (decoded is String) return decoded.trim();
    } catch (_) {
      // مش JSON: بنجرّب التوكن الخام تحت.
    }
    if (!text.contains('\n') &&
        text.length >= 8 &&
        RegExp(r'^[A-Za-z0-9_.:-]+$').hasMatch(text)) {
      return text;
    }
    return '';
  }

  /// مفتاح قديم محفوظ في صندوق الإعدادات من نسخة كانت فيها خانة للمفتاح.
  ///
  /// مفيش واجهة بتكتبه أو بتمسحه دلوقتي، بس بيفضل شغال كخطة تانية لو
  /// مفيش مفتاح في البناء.
  static String? keyOverride;

  /// اسم المفتاح في صندوق الإعدادات.
  static const String storageKey = 'quranlabKey';

  /// الأولوية: مفتاح صريح، وبعده مفتاح البناء، وبعده المحفوظ في التطبيق.
  ///
  /// مفتاح البناء بيكسب على المحفوظ عن قصد، عشان جهاز فيه مفتاح قديم غلط
  /// ما يغطّيش على المفتاح الصح اللي جاي مع النسخة.
  static String resolveKey({
    String? explicit,
    String? fromBuild,
    String? fromAsset,
    String? stored,
  }) {
    if (explicit != null && explicit.isNotEmpty) return explicit;
    if (fromBuild != null && fromBuild.isNotEmpty) return fromBuild;
    if (fromAsset != null && fromAsset.isNotEmpty) return fromAsset;
    return stored ?? '';
  }

  String get _key => resolveKey(
        explicit: _explicitKey,
        fromBuild: buildKey,
        fromAsset: assetKey,
        stored: keyOverride,
      );

  /// فيه مفتاح من أي مصدر؟ لو لأ، الصفحة بتتقري عادي من غير تسميع.
  bool get hasKey => _key.isNotEmpty;

  /// بيتنده مرة واحدة عند بدء التطبيق: بيقرا المفتاح المحفوظ لو موجود.
  static void loadStoredKey() {
    try {
      final stored = Hive.box('settings').get(storageKey);
      if (stored is String && stored.trim().isNotEmpty) {
        keyOverride = stored.trim();
      }
    } catch (_) {}
  }

  /// بيحفظ مفتاح جديد (أو يمسحه لو فاضي). بيرجّع true لو اتحفظ.
  static Future<bool> saveKey(String raw) async {
    final value = raw.trim();
    try {
      if (value.isEmpty) {
        await Hive.box('settings').delete(storageKey);
        keyOverride = null;
      } else {
        await Hive.box('settings').put(storageKey, value);
        keyOverride = value;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static TajweedClient? _client;
  static TajweedModel? _model;
  static Future<TajweedModel>? _loading;

  TajweedModel? get model => _model;

  /// بيتأكد إن المفتاح مقبول من السيرفر: بيفتح العميل (مرة واحدة في العملية
  /// زي باقي الاستخدام) وبيسأل عن التخزين — نداء خفيف ما بينزّلش الموديل.
  ///
  /// بيرجّع null لو تمام، أو جملة قصيرة تتعرض للمستخدم. المفتاح نفسه ما
  /// بيتطبعش ولا بيتسجلش في أي مكان.
  Future<String?> checkKey() async {
    if (!hasKey) return 'مفيش مفتاح محفوظ';
    try {
      _client ??= await TajweedClient.create(_key);
      await _client!.storage();
      return null;
    } on TajweedError catch (e) {
      // مفتاح غلط ما يخليش عميل عالق في العملية.
      _client = null;
      switch (e.code) {
        case TajweedErrorCode.needsConnection:
          return 'محتاج نت عشان نتأكد من المفتاح';
        case TajweedErrorCode.invalidKey:
        case TajweedErrorCode.serverRejected:
          return 'المفتاح مش مقبول';
        default:
          return 'المفتاح مش شغال دلوقتي';
      }
    } catch (_) {
      _client = null;
      return 'مش قادرين نتأكد من المفتاح دلوقتي';
    }
  }

  /// Opens the model once. The first call downloads about 56 MB; after that it
  /// comes from the device and works offline.
  Future<TajweedModel> load({void Function(int done, int total)? onProgress}) {
    if (!hasKey) {
      throw const TajweedError(
        TajweedErrorCode.invalidKey,
        'No QURANLAB_KEY was passed at build time.',
      );
    }
    final existing = _model;
    if (existing != null) return Future.value(existing);
    return _loading ??= _load(onProgress).whenComplete(() => _loading = null);
  }

  Future<TajweedModel> _load(void Function(int done, int total)? onProgress) async {
    final client = _client ??= await TajweedClient.create(_key);
    final model = await client.model(onProgress: onProgress);
    _model = model;
    return model;
  }

  /// نفس المسار بالظبط من غير مايك: جلسة مغذية بعيّنة صوت جاهزة من الـ SDK.
  Future<TajweedSession> listenFromClip({
    required TajweedModel model,
    required TajweedClip clip,
  }) =>
      model.listenFrom(
        clip,
        options: const TajweedSessionOptions(
          endOnSilenceMs: 1500,
          backend: TajweedSessionBackend.cpu,
        ),
      );

  /// العيّنات الصوتية اللي الـ SDK بينزّلها مع الموديل (بتتغذى للمحرك من غير مايك).
  List<TajweedClip> get sampleClips => _model?.sampleClips ?? const [];

  /// ما على الجهاز من ملفات المحرك، ونبذة تشخيص من الـ SDK — نص واحد قصير
  /// يتعرض على الشاشة لما التحميل يفشل، عشان نعرف السبب من غير لوج.
  Future<String> diagnoseText() async {
    final client = _client;
    if (client == null) return 'مفيش اتصال بالسيرفر';
    final out = <String>[];
    try {
      final storage = await client.storage();
      final models = storage.models
          .map((m) => '${m.version}/${m.build} ${(m.bytes / 1000000).round()}MB')
          .join(', ');
      out.add(models.isEmpty ? 'مفيش موديل على الجهاز' : 'الموديل: $models');
    } catch (e) {
      out.add('تخزين: $e');
    }
    try {
      final d = await client.diagnose();
      final text = d.toString().replaceAll('\n', ' ');
      out.add(text.length > 220 ? '${text.substring(0, 220)}…' : text);
    } catch (e) {
      out.add('تشخيص: $e');
    }
    return out.join('\n');
  }

  /// تقرير كامل عن سبب رفض المحرك: سبب الرفض من الـ SDK (`cause.reason`)،
  /// وكود الخطأ وحالة الـ HTTP، ورسالة الـ SDK، وتقرير `diagnose()` كامل
  /// زي ما الـ SDK كتبه (من غير ما نقصّه).
  ///
  /// ده اللي بيتعرض على الشاشة وقت الفشل، عشان السبب يبقى معروف من غير لوج.
  Future<String> failureReport(TajweedError error) async {
    final out = <String>[];
    final cause = error.cause;
    out.add('سبب الرفض: ${cause?.reason ?? '-'}'
        '${cause?.stage != null ? ' / مكانه: ${cause!.stage}' : ''}');
    out.add('كود الخطأ: ${error.code}'
        '${cause?.httpStatus != null ? ' (HTTP ${cause!.httpStatus})' : ''}');
    if (cause?.errorName != null) out.add('اسم الخطأ: ${cause!.errorName}');
    if (cause?.errorCode != null) out.add('كود السيرفر: ${cause!.errorCode}');
    out.add('رسالة SDK: ${error.message}');
    final client = _client;
    if (client == null) {
      out.add('مفيش عميل مفتوح على السيرفر');
      return out.join('\n');
    }
    try {
      final d = await client.diagnose();
      out.add('المفتاح مقبول؟ ${d.keyAccepted} — السبب: ${d.keyReason ?? '-'}');
      out.add('SDK: ${d.sdkVersion}'
          '${d.sdkLatest != null ? ' (الأحدث ${d.sdkLatest})' : ''}'
          ' — الإعدادات: ${d.config}');
      out.add('الموديل: ${d.modelVersion ?? '-'}'
          ' — المحرك: ${d.backend ?? '-'} — المايك: ${d.microphone}');
      if (d.lastError != null) out.add('آخر خطأ: ${d.lastError}');
      out.add('تقرير SDK:\n${d.json}');
    } catch (e) {
      out.add('تعذّر قراءة تشخيص الـ SDK: $e');
    }
    return out.join('\n');
  }

  /// One take from the SDK's own microphone. The SDK asks for the permission
  /// itself; a refusal comes back as `microphone_denied`.
  Future<TajweedSession> listen({
    required TajweedModel model,
    int endOnSilenceMs = 15000,
    bool cpuOnly = true,
  }) {
    return model.listen(
      options: TajweedSessionOptions(
        endOnSilenceMs: endOnSilenceMs,
        // The CPU engine runs the same bits on every device. The accelerator
        // build (an NPU on some Android phones) is what can abort the process
        // on a device whose promotion is wrong, so the page stays on the CPU
        // engine until the accelerator is proven on that phone.
        backend: cpuOnly
            ? TajweedSessionBackend.cpu
            : TajweedSessionBackend.auto,
      ),
    );
  }

  /// Kept for a caller that wants to free the engine. The tasmee page never
  /// calls it: a closed model cannot be opened again in the same process.
  static Future<void> shutdown() async {
    await _model?.close();
    await _client?.close();
    _model = null;
    _client = null;
  }
}

/// One sentence for a failure code. Compare codes, never messages.
String tasmeeMessageFor(String code) {
  switch (code) {
    case TajweedErrorCode.needsConnection:
      return 'محتاج نت أول مرة علشان نحمّل محرك التسميع';
    case TajweedErrorCode.microphoneDenied:
    case TajweedErrorCode.microphoneUnavailable:
      return 'لازم تسمح باستخدام المايك';
    case TajweedErrorCode.invalidKey:
    case TajweedErrorCode.serverRejected:
      return 'التسميع متوقف دلوقتي';
    case TajweedErrorCode.referenceMissing:
      return 'بيانات الآيات مش موجودة';
    case TajweedErrorCode.runtimeUnsupported:
      return 'التسميع مش شغال على الجهاز ده';
    default:
      return 'حصلت مشكلة، جرب تاني';
  }
}

/// Loads the model and reports progress, so a page can await one call.
@immutable
class TasmeeLoadState {
  const TasmeeLoadState({this.progress, this.error});

  final double? progress;
  final String? error;
}
