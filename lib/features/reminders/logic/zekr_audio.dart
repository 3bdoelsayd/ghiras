import '../models/zekr_reminder_settings.dart';

/// أسماء ملفات صوت الذكر.
///
/// الصوت بيتشغّل من الإشعار نفسه زي الأذان، وده معناه إن الملف لازم يبقى
/// ملف أندرويد أصلي في `android/app/src/main/res/raw/` مش asset عادي.
/// الملفات مش متضمّنة في الريبو (زي `azan.mp3`) لأنها تسجيلات القارئ.
///
/// لما تحط الملفات، سجّل أسماءها في [bundledRawSounds]، والاختبار
/// `test/zekr_audio_assets_test.dart` بيتأكد إن كل اسم مسجّل موجود فعلاً
/// على القرص، وإن كل ملف موجود متسجّل. من غير كده التذكير بيرن نغمة
/// الإشعار الافتراضية بدل صوت القارئ.
class ZekrAudio {
  ZekrAudio._();

  /// رقم نسخة القناة. أندرويد بيثبّت صوت القناة أول ما تتعمل، فلو الصوت
  /// اتغيّر لازم الرقم ده يزيد عشان قناة جديدة تتعمل (زي `prayer_v8`).
  static const int channelVersion = 1;

  /// الأسماء المتوقعة في `res/raw`، من غير امتداد.
  static String rawName(ZekrReciter reciter, ZekrItem item) =>
      'zekr_${reciter.id}_${item.id}';

  /// معرّف قناة الإشعارات. قناة لكل قارئ ولكل ذكر عشان كل تذكير يطلع بصوت
  /// الذكر بتاعه.
  static String channelId(ZekrReciter reciter, ZekrItem item) =>
      '${rawName(reciter, item)}_v$channelVersion';

  static String channelName(ZekrReciter reciter, ZekrItem item) =>
      'تذكير ${item.label} - ${reciter.label}';

  /// الأسماء اللي ملفاتها متضمّنة فعلاً في `res/raw`.
  ///
  /// فاضية دلوقتي: مفيش صوت مرخّص متضمّن، فالتذكير بيطلع بنغمة الإشعار
  /// الافتراضية. زوّد الأسماء هنا بعد ما تحط الملفات.
  static const Set<String> bundledRawSounds = <String>{};

  static bool isBundled(ZekrReciter reciter, ZekrItem item) =>
      bundledRawSounds.contains(rawName(reciter, item));

  /// اسم ملف الصوت لو متضمّن، وإلا null (يعني نغمة النظام).
  static String? rawSoundName(ZekrReciter reciter, ZekrItem item) =>
      isBundled(reciter, item) ? rawName(reciter, item) : null;

  /// ملف الصوت على iOS لازم يبقى في حزمة التطبيق بنفس الاسم + الامتداد.
  static String? iOSSoundName(ZekrReciter reciter, ZekrItem item) {
    final raw = rawSoundName(reciter, item);
    return raw == null ? null : '$raw.mp3';
  }

  static bool get hasAnyBundledSound => bundledRawSounds.isNotEmpty;
}
