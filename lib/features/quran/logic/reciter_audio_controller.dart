import 'package:get/get.dart';
import 'package:audioplayers/audioplayers.dart';
import '../data/reciters_data.dart';

/// مدير تشغيل الصوت المرجعي للقراء
class ReciterAudioController extends GetxController {
  final AudioPlayer _audioPlayer = AudioPlayer();

  final isPlaying = false.obs;
  final isLoading = false.obs;
  final currentReciter = Rxn<ReciterData>();
  final currentSurah = 0.obs;
  final currentAyah = 0.obs;
  final errorMessage = ''.obs;
  final progress = 0.0.obs;
  final duration = Duration.zero.obs;
  final position = Duration.zero.obs;

  @override
  void onInit() {
    super.onInit();
    _setupListeners();
  }

  void _setupListeners() {
    _audioPlayer.onPlayerStateChanged.listen((state) {
      isPlaying.value = state == PlayerState.playing;
    });

    _audioPlayer.onDurationChanged.listen((d) {
      duration.value = d;
    });

    _audioPlayer.onPositionChanged.listen((p) {
      position.value = p;
      if (duration.value.inMilliseconds > 0) {
        progress.value = p.inMilliseconds / duration.value.inMilliseconds;
      }
    });

    _audioPlayer.onPlayerComplete.listen((_) {
      stop();
    });
  }

  /// تعيين القارئ الحالي
  void setReciter(ReciterData reciter) {
    currentReciter.value = reciter;
  }

  /// تشغيل آية محددة
  Future<void> playAyah(int surah, int ayah, {ReciterData? reciter}) async {
    try {
      errorMessage.value = '';
      isLoading.value = true;

      final r = reciter ?? currentReciter.value;
      if (r == null) {
        errorMessage.value = 'يرجى اختيار قارئ أولاً';
        isLoading.value = false;
        return;
      }

      currentSurah.value = surah;
      currentAyah.value = ayah;
      currentReciter.value = r;

      final audioUrl = r.audioUrlForAyah(surah, ayah);

      if (r.isLocal) {
        await _audioPlayer.play(AssetSource(audioUrl));
      } else {
        await _audioPlayer.play(UrlSource(audioUrl));
      }

      isLoading.value = false;
    } catch (e) {
      errorMessage.value = 'خطأ في تشغيل الصوت: $e';
      isLoading.value = false;
      isPlaying.value = false;
    }
  }

  /// تشغيل رابط صوت مباشر (زي ملف كلمة واحدة من Quran.com).
  Future<bool> playUrl(String url) async {
    try {
      errorMessage.value = '';
      isLoading.value = true;
      await _audioPlayer.play(UrlSource(url));
      isLoading.value = false;
      return true;
    } catch (e) {
      errorMessage.value = 'خطأ في تشغيل الصوت: $e';
      isLoading.value = false;
      isPlaying.value = false;
      return false;
    }
  }

  /// إيقاف التشغيل مؤقتاً
  Future<void> pause() async {
    await _audioPlayer.pause();
  }

  /// استئناف التشغيل
  Future<void> resume() async {
    await _audioPlayer.resume();
  }

  /// إيقاف التشغيل نهائياً
  Future<void> stop() async {
    await _audioPlayer.stop();
    progress.value = 0.0;
    position.value = Duration.zero;
  }

  /// تغيير موضع التشغيل
  Future<void> seek(Duration position) async {
    await _audioPlayer.seek(position);
  }

  @override
  void onClose() {
    _audioPlayer.dispose();
    super.onClose();
  }
}
