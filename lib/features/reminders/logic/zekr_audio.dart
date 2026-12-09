import '../models/zekr_reminder_settings.dart';

/// أسماء ملفات صوت الذكر.
///
/// الصوت بيتشغّل من الإشعار نفسه زي الأذان، وده معناه إن الملف لازم يبقى
/// ملف أندرويد أصلي في `android/app/src/main/res/raw/` مش asset عادي.
///
/// الملفين اللي التطبيق بيشحنهم معاه (الصلاة على النبي وسبحان الله) متضمّنين
/// في الريبو ومستثنيين من الـ ignore في `.gitignore`، والباقي لسه مرفوض.
/// الاختبار `test/zekr_audio_assets_test.dart` بيتأكد إن كل اسم في
/// [bundledRawSounds] موجود فعلاً على القرص، وإن كل ملف `zekr_*.mp3` موجود
/// متسجّل. من غير كده التذكير بيرن نغمة الإشعار الافتراضية بتاعة التليفون.
class ZekrAudio {
  ZekrAudio._();

  /// رقم نسخة القناة. أندرويد بيثبّت صوت القناة أول ما تتعمل، فلو الصوت
  /// اتغيّر لازم الرقم ده يزيد عشان قناة جديدة تتعمل (زي `prayer_v8`).
  ///
  /// اتزوّد لـ ٢ لما الصوت اتضمّن: القنوات اللي اتعرّفت في النسخة الأولى
  /// على تابلته كانت من غير صوت، وأندرويد مش بيغيّر صوت قناة موجودة، فالحل
  /// قناة جديدة بمعرّف جديد.
  static const int channelVersion = 2;

  /// معرّفات قنوات النسخة الأولى اللي بتتشال عشان مايفضلش عنده قناتين
  /// لنفس التذكير في إعدادات الإشعارات. القايمة مكتوبة بالإيد لأن الأذكار
  /// اللي كانت في النسخة الأولى اتشالت من الـ enum.
  static const List<String> legacyChannelIds = <String>[
    'zekr_qatami_salawat_v1',
    'zekr_qatami_subhan_allah_v1',
    'zekr_qatami_alhamdulillah_v1',
    'zekr_qatami_la_ilaha_illa_allah_v1',
    'zekr_qatami_allahu_akbar_v1',
  ];

  /// الأسماء المتوقعة في `res/raw`، من غير امتداد.
  static String rawName(ZekrReciter reciter, ZekrItem item) =>
      'zekr_${reciter.id}_${item.id}';

  /// معرّف قناة الإشعارات. قناة لكل قارئ ولكل ذكر عشان كل تذكير يطلع بصوت
  /// الذكر بتاعه.
  static String channelId(ZekrReciter reciter, ZekrItem item) =>
      '${rawName(reciter, item)}_v$channelVersion';

  /// اسم القناة اللي بيظهر في إعدادات الإشعارات.
  static String channelName(ZekrItem item) => 'تذكير ${item.label}';

  /// وصف القناة في إعدادات الإشعارات.
  static String channelDescription(ZekrReciter reciter, ZekrItem item) =>
      'تذكير ${item.label} بصوت ${reciter.label}';

  /// الأسماء اللي ملفاتها متضمّنة فعلاً في `res/raw`.
  ///
  /// الملفين دول هما اللي بيشحنوا مع التطبيق، وكل واحد بيرن مع الذكر بتاعه:
  /// `zekr_qatami_salawat.mp3` (٦ ثواني) و`zekr_qatami_subhan_allah.mp3`
  /// (٣.٥ ثانية). أي ذكر مالوش ملف بيرجع لنغمة الإشعار الافتراضية.
  static const Set<String> bundledRawSounds = <String>{
    'zekr_qatami_salawat',
    'zekr_qatami_subhan_allah',
  };

  static bool isBundled(ZekrReciter reciter, ZekrItem item) =>
      bundledRawSounds.contains(rawName(reciter, item));

  /// اسم ملف الصوت لو متضمّن، وإلا null (يعني نغمة النظام).
  static String? rawSoundName(ZekrReciter reciter, ZekrItem item) =>
      isBundled(reciter, item) ? rawName(reciter, item) : null;

  /// ملف الصوت على iOS لازم يبقى في جذر حزمة التطبيق بنفس الاسم + الامتداد.
  ///
  /// iOS مش بيقبل mp3 كصوت إشعار رسمياً: آبل بتقول إن الصوت لازم يبقى في
  /// حاوية `aiff` أو `wav` أو `caf` وبصيغة Linear PCM أو MA4 أو µLaw أو aLaw.
  /// عشان كده الملفين متحوّلين لـ wav (PCM 16-bit، مونو، 22.05kHz) وحاطّينهم
  /// في `ios/Runner/`، ومسجّلين في Resources build phase عشان ينزلوا في جذر
  /// الحزمة. نفس التسجيل بالظبط، بس حاوية مقروءة للـ iOS.
  static String? iOSSoundName(ZekrReciter reciter, ZekrItem item) {
    final raw = rawSoundName(reciter, item);
    return raw == null ? null : '$raw.wav';
  }

  /// أسماء ملفات iOS المتضمّنة (الاسم + الامتداد)، لعمل اختبارات التطابق
  /// بين اللي في الكود واللي على القرص.
  static Set<String> get iOSBundleFiles =>
      bundledRawSounds.map((name) => '$name.wav').toSet();

  static bool get hasAnyBundledSound => bundledRawSounds.isNotEmpty;
}
