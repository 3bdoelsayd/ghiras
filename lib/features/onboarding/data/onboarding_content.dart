import 'package:flutter/material.dart';

/// كل نصوص شاشات الترحيب في الملف ده وبس.
///
/// عشان أي تعديل في الكلام (زي ما المستخدم طلب) يبقى في مكان واحد من غير ما
/// نلمس التصميم. الصور كلها لقطات حقيقية من شاشات التطبيق نفسه، في
/// `assets/onboarding/`.
class OnboardingPage {
  const OnboardingPage({
    required this.title,
    required this.body,
    this.image,
    this.layout = OnboardingLayout.portrait,
    this.bullets = const <String>[],
    this.highlight,
  });

  /// العنوان الكبير.
  final String title;

  /// الجملة اللي تحت العنوان.
  final String body;

  /// صورة الشخصية (WebP مضغوطة، أقصى عرض ٨٠٠ بكسل).
  final String? image;

  /// شكل الشاشة: صورة كبيرة فوق، أو شخصية في النص، أو نص بس.
  final OnboardingLayout layout;

  /// نقاط قصيرة تظهر تحت الشرح.
  final List<String> bullets;

  /// سطر مميز يظهر في كارت ذهبي (اختياري).
  final String? highlight;
}

/// شكل شاشة الترحيب.
enum OnboardingLayout {
  /// صورة كبيرة أعلى الشاشة بتدوب في الخلفية الخضرا.
  hero,

  /// شخصية في نص الشاشة والنص تحتها.
  portrait,

  /// نص بس، من غير صورة (شاشة الدعاء).
  plain,
}

/// عدد القراء اللي التطبيق بيجيبهم فعلاً من mp3quran (اتأكدنا منه ١١ ديسمبر
/// ٢٠٢٦: ٢٤٥ قارئ). الرقم في الكلام أقل منه، ومكتوب بصيغة «أكثر من» عشان
/// ما يبقاش وعد برقم ثابت.
const String quranLabRecitersClaim = 'أكثر من 240 قارئ';

/// رابط التطبيق على جوجل بلاي، اللي زرار المشاركة بيبعته.
const String playStoreUrl =
    'https://play.google.com/store/apps/details?id=com.ghiras.app';

/// نص المشاركة.
const String onboardingShareText =
    'غِراس — قرآن وتلاوات وذكر وأذان وقبلة في تطبيق واحد، بلا إعلانات.\n'
    'حمّله من هنا: $playStoreUrl';

/// شاشات الترحيب، بالترتيب. خمس شاشات كحد أقصى.
const List<OnboardingPage> onboardingPages = <OnboardingPage>[
  OnboardingPage(
    title: 'أهلاً بك في غِراس',
    body: 'اغرس خير في يومك.\n'
        'قرآن وتلاوات وذكر وأذان وقبلة، في تطبيق واحد بسيط، بلا إعلانات.',
    image: 'assets/onboarding/hero_both.webp',
    layout: OnboardingLayout.hero,
  ),
  OnboardingPage(
    title: 'المصحف كامل، و$quranLabRecitersClaim',
    body: 'اقرأ المصحف صفحة صفحة، واسمع نفس الصفحة بأصوات قراء كتير، '
        'وانتقل بين السور في ثانية.',
    image: 'assets/onboarding/char_young.webp',
    bullets: <String>[
      'المصحف كامل بخط المصحف',
      quranLabRecitersClaim,
      'تحميل التلاوات للاستماع بلا نت',
    ],
  ),
  OnboardingPage(
    title: 'ذكرك في كل وقت',
    body: 'السبحة والتسبيح، والأذكار كلها، ومواقيت الصلاة والأذان، والقبلة، '
        'والراديو، وأساسيات الإسلام — كله في مكان واحد.',
    image: 'assets/onboarding/char_old.webp',
    bullets: <String>[
      'سبحة إلكترونية بتعدّ لك',
      'أذكار الصباح والمساء والنوم',
      'أذان ومواقيت صلاة على توقيت مكانك',
    ],
  ),
  OnboardingPage(
    title: 'تسميع وقراءة مع التصحيح',
    body: 'اقرأ والنص قدامك، والنظام يتابعك كلمة بكلمة ويصحح لك بصوت القارئ.',
    image: 'assets/onboarding/char_phone.webp',
    bullets: <String>[
      'الكلمة اللي بتقراها بتظهر، واللي جاية بتستنى دورها',
      'تصحيح الكلمة الغلط بصوت القارئ',
      'مؤشر بيمشي معاك من غير ما تقف',
    ],
  ),
  OnboardingPage(
    title: 'دعاء',
    body: 'اللهم اغفر لمن سعى في هذا العمل، وبارك له في عمره وعمله، '
        'واجعله صدقة جارية له. اللهم بارك في كل من ساهم فيه أو تصدق عليه.',
    layout: OnboardingLayout.plain,
  ),
];
