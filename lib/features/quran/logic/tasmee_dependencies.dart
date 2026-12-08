import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:quran/quran.dart' as quran;

import 'mushaf_controller.dart';
import 'quran_audio_controller.dart';

/// شاشة التسميع بتقرأ QuranAudioController و MushafController في أول build.
///
/// الطريق القديم (تسميع من صفحة المصحف) كان بيمر على شاشة المصحف اللي بتسجّل
/// QuranAudioController. تاب «تسميع» الجديد بيفتح الشاشة على طول من غير ما يمر
/// عليها، فـ Get.find كان بيرمي «"QuranAudioController" not found» والشاشة
/// بتبقى حمرا. الدالة دي بتتأكد إن اللي محتاجينه متسجل قبل أي قراءة، وبتتنادى
/// من initState في شاشة التسميع فبتغطي كل طرق الدخول.
void ensureTasmeeDependencies() {
  if (!Get.isRegistered<MushafController>()) {
    Get.put(MushafController(), permanent: true);
  }
  if (!Get.isRegistered<AudioPlayer>()) {
    Get.put(AudioPlayer(), permanent: true);
  }
  if (!Get.isRegistered<QuranAudioController>()) {
    Get.put(QuranAudioController(), permanent: true);
  }
}

/// الصفحات اللي بيتنقّل بينها في شاشة التسميع.
///
/// وضع الصفحة: كل المصحف (604 صفحة). وضع «تسميع سورة»: صفحات السورة دي بس،
/// عشان القلب ما يطلعش لسورة تانية.
List<int> tasmeePages({int? surah, required int pageNumber}) {
  if (surah == null) return List<int>.generate(604, (i) => i + 1);
  final pages = quran.getSurahPages(surah);
  return pages.isEmpty ? <int>[pageNumber] : pages;
}

/// مكان الصفحة جوه [pages]، أو 0 لو مش موجودة.
int tasmeePageIndex(List<int> pages, int pageNumber) {
  final at = pages.indexOf(pageNumber);
  return at < 0 ? 0 : at;
}
