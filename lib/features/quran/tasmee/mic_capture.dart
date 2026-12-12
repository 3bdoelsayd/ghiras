import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:record/record.dart';

/// التقاط المايك للتسميع بإعداداتنا، بدل ما الـSDK يفتح المايك بنفسه.
///
/// السبب: الـSDK بيفتح AudioRecord على ٤٨٠٠٠ هرتز بمصدر المايك الافتراضي
/// وبمعالجة صوت النظام شغالة، والمحرك بيشتغل على ١٦٠٠٠. النتيجة على جهاز
/// المستخدم إن المحرك بيكتب فونيمات مشوّشة (exact ≈ ٥٪)، مع إن نفس المحرك
/// على تسجيل نضيف بيطلع ٩٨٪. هنا بنفتح المايك بـ:
/// - ١٦٠٠٠ هرتز مونو (نفس تردد المحرك، من غير إعادة تعيين تردد)
/// - مصدر voiceRecognition (من غير معالجة محادثة)
/// - AGC ومكافحة الصدى وقمع الضوضاء مقفولين
///
/// وكمان بيطلع مستوى الصوت (RMS) لكل بلوك، فبنقدر نعرف السكوت من الإشارة
/// نفسها مش من مخرج الموديل.
class MicCapture {
  MicCapture({this.sampleRate = 16000});

  final int sampleRate;
  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;

  /// آخر مستوى صوت مقاس (0..1) ووقت القياس بالمللي.
  double level = 0;
  int levelAt = 0;

  /// هل فيه صوت حقيقي دلوقتي؟ (RMS فوق الحد)
  bool get audible =>
      level >= 0.012 &&
      DateTime.now().millisecondsSinceEpoch - levelAt < 400;

  /// يفتح المايك ويبعت كل بلوك للمحرك كعيّنات float.
  ///
  /// بيرجع false لو الإذن مرفوض أو المايك مش قادر يفتح — ساعتها اللي بينادي
  /// بيرجع لمسار الـSDK.
  Future<bool> start(void Function(Float32List) onSamples) async {
    try {
      if (!await _recorder.hasPermission()) return false;
      final stream = await _recorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        autoGain: false,
        echoCancel: false,
        noiseSuppress: false,
        androidConfig: AndroidRecordConfig(
          audioSource: AndroidAudioSource.voiceRecognition,
          useLegacy: false,
        ),
        iosConfig: IosRecordConfig(
          categoryOptions: [
            IosAudioCategoryOption.allowBluetooth,
            IosAudioCategoryOption.defaultToSpeaker,
          ],
        ),
      ));
      _sub = stream.listen((bytes) {
        final samples = pcm16ToFloat(bytes);
        if (samples.isEmpty) return;
        _updateLevel(samples);
        onSamples(samples);
      }, onError: (_) {}, cancelOnError: false);
      return true;
    } catch (_) {
      return false;
    }
  }

  void _updateLevel(Float32List samples) {
    var sum = 0.0;
    for (final s in samples) {
      sum += s * s;
    }
    final rms = math.sqrt(sum / samples.length);
    final now = DateTime.now().millisecondsSinceEpoch;
    // المتوسط الخفيف بيمنع القفزات بين البلوكات.
    level = level * 0.4 + rms * 0.6;
    levelAt = now;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    level = 0;
    try {
      await _recorder.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    await stop();
    try {
      await _recorder.dispose();
    } catch (_) {}
  }
}

/// PCM 16-bit little endian → float في المدى -1..1 (اللي المحرك بياخده).
Float32List pcm16ToFloat(Uint8List bytes) {
  final n = bytes.length ~/ 2;
  if (n == 0) return Float32List(0);
  final data = ByteData.sublistView(bytes);
  final out = Float32List(n);
  for (var i = 0; i < n; i++) {
    out[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
  }
  return out;
}

/// مستوى الصوت (RMS) لعيّنات float.
double rmsOf(Float32List samples) {
  if (samples.isEmpty) return 0;
  var sum = 0.0;
  for (final s in samples) {
    sum += s * s;
  }
  return math.sqrt(sum / samples.length);
}
