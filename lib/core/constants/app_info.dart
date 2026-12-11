/// بيانات النسخة اللي بتتعرض للمستخدم.
///
/// النسخة الحقيقية اللي بتتبني هي اللي في `pubspec.yaml`، والثابت ده لازم
/// يطابقها. عشان ما يغلطش تاني، فيه اختبار (`test/app_info_test.dart`)
/// بيقرا pubspec ويقارن — لو الاتنين اختلفوا الاختبار بيفشل.
class AppInfo {
  const AppInfo._();

  /// اسم النسخة زي ما هو في pubspec (الجزء اللي قبل +).
  static const String version = '2.0.0';

  /// رقم البيلد زي ما هو في pubspec (الجزء اللي بعد +).
  static const String build = '21';

  /// اللي بيتعرض تحت في الإعدادات.
  static String get display => '$version+$build';
}
