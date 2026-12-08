import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';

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
