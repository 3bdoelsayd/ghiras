import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:ghiras/features/quran/logic/mushaf_controller.dart';
import 'package:ghiras/features/quran/logic/quran_audio_controller.dart';
import 'package:ghiras/features/quran/logic/tasmee_dependencies.dart';

/// مش بنفتح قاعدة بيانات في الاختبار؛ المهم إن الكنترولر متسجل زي بداية التطبيق.
class _NoDbMushaf extends MushafController {
  @override
  // ignore: must_call_super — بنتجنّب فتح قاعدة البيانات في الاختبار.
  void onInit() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(Get.reset);

  test('الدخول للتسميع من غير QuranAudioController بيسجّله', () {
    // زي بداية التطبيق: المصحف والـ player متسجلين، والأوديو لأ — وده اللي كان
    // بيحصل لما يفتح التسميع من تاب «تسميع» من غير ما يمر على شاشة المصحف.
    Get.put<MushafController>(_NoDbMushaf(), permanent: true);
    Get.put(AudioPlayer(), permanent: true);
    expect(Get.isRegistered<QuranAudioController>(), isFalse);

    ensureTasmeeDependencies();

    expect(Get.isRegistered<QuranAudioController>(), isTrue);
    // السطر اللي كان بيرمي على الجهاز:
    expect(Get.find<QuranAudioController>(), isA<QuranAudioController>());
  });

  test('النداء أكتر من مرة ما بيعملش تسجيل مكرر', () {
    Get.put<MushafController>(_NoDbMushaf(), permanent: true);
    ensureTasmeeDependencies();
    final first = Get.find<QuranAudioController>();
    ensureTasmeeDependencies();
    expect(identical(Get.find<QuranAudioController>(), first), isTrue);
  });

  test('كنترولر مسجّل قبل كده ما بيتغيّرش', () {
    Get.put<MushafController>(_NoDbMushaf(), permanent: true);
    Get.put(AudioPlayer(), permanent: true);
    final existing = Get.put(QuranAudioController());
    ensureTasmeeDependencies();
    expect(identical(Get.find<QuranAudioController>(), existing), isTrue);
  });
}
