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
    this.pose,
    this.floating = false,
    this.fullBody = false,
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

  /// اسم الوضعية اللي الشاشة محتاجاها من الفنان (شاب/عجوز/ست + الوضع).
  /// لما ملفات الوضعيات توصل، دي اللي بتتحوّل لمسار الصورة.
  final String? pose;

  /// الشخصية عايمة على طولها (PNG مقصوص الخلفية) بدل ما تكون جوه دايرة.
  /// بيتفعّل لما وضعيات الفنان الشفافة تتحط مكان الصور المربعة.
  final bool floating;

  /// الشخصية واقفة بكامل جسمها (من الراس للرجلين): بتتحجّم بارتفاع المساحة
  /// الفاضية فوق العنوان، وعرضها = الارتفاع / ٢.٣ عشان نسبة الصورة تفضل زي
  /// ما هي من غير قص ولا تمديد.
  final bool fullBody;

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
    pose: 'young_phone_out',
    title: 'أهلاً بك في غِراس',
    body: 'اغرس خير في يومك.\n'
        'قرآن وتلاوات وذكر وأذان وقبلة، في تطبيق واحد بسيط، بلا إعلانات.',
    image: 'assets/onboarding/pose_young_phone_standing.webp',
    fullBody: true,
    bullets: <String>[
      'بلا إعلانات، وبلا حساب تسجّل بيه',
      'خفيف، وباللغة العربية',
    ],
  ),
  OnboardingPage(
    pose: 'woman_phone_tasbeeh',
    title: 'كل اللي تحتاجه في يومك',
    body: 'المصحف كامل، و$quranLabRecitersClaim، والسبحة والتسبيح، '
        'والأذكار، ومواقيت الصلاة والأذان، والقبلة، والراديو، '
        'وأساسيات الإسلام.',
    image: 'assets/onboarding/pose_woman_phone_tasbeeh.webp',
    floating: true,
    bullets: <String>[
      'المصحف كامل بخط المصحف',
      quranLabRecitersClaim,
      'سبحة وأذكار ومواقيت وقبلة وراديو',
    ],
  ),
  OnboardingPage(
    pose: 'old_listening',
    title: 'اسمع بصوت اللي بتحبهم',
    body: 'تلاوات المنشاوي والحصري والبنا وغيرهم، صفحة صفحة — '
        'ونزّلها على جهازك تسمعها من غير نت.',
    image: 'assets/onboarding/pose_old_radio.webp',
    floating: true,
    bullets: <String>[
      'المنشاوي · الحصري · البنا',
      'تحميل التلاوات للاستماع بلا نت',
      'استكمال التلاوة من حيث وقفت',
    ],
  ),
  OnboardingPage(
    pose: 'young_phone_tasmee',
    title: 'تسميع وقراءة مع التصحيح',
    body: 'اقرأ والنص قدامك، والتطبيق بيسمع قراءتك ويتابعك كلمة بكلمة، '
        'ويصحح لك الغلط بصوت القارئ.',
    image: 'assets/onboarding/pose_young_phone_tasmee.webp',
    floating: true,
    bullets: <String>[
      'الكلمة اللي بتقراها بتظهر، واللي جاية بتستنى دورها',
      'تصحيح الكلمة الغلط بصوت القارئ',
      'مؤشر بيمشي معاك من غير ما تقف',
    ],
  ),
  OnboardingPage(
    pose: 'all_dua',
    title: 'دعاء',
    body: 'اللهم اغفر لمن سعى في هذا العمل، وبارك له في عمره وعمله، '
        'واجعله صدقة جارية له. اللهم بارك في كل من ساهم فيه أو تصدق عليه.',
    image: 'assets/onboarding/pose_all_dua.webp',
    layout: OnboardingLayout.plain,
  ),
];
