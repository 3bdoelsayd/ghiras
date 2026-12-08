import 'package:flutter/material.dart';

/// لوحة ألوان واحدة لكل وضع عرض.
///
/// الفاتح والداكن بيتعرّفوا هنا مرة واحدة، و[AppColors] بترجع قيم الوضع
/// الحالي. أي شاشة بتقرأ من [AppColors] بتتظبط لوحدها لما الوضع يتغير.
@immutable
class AppPalette {
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceSunken;
  final Color quranPage;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color primary;
  final Color primaryFill;
  final Color onPrimary;
  final Color secondary;
  final Color accent;
  final Color gold;
  final Color prayerCardGrad1;
  final Color prayerCardGrad2;
  final Color border;
  final Color divider;
  final Color shadow;
  final Color glassBorder;
  final Color glassBg;

  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceSunken,
    required this.quranPage,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.primaryFill,
    required this.onPrimary,
    required this.secondary,
    required this.accent,
    required this.gold,
    required this.prayerCardGrad1,
    required this.prayerCardGrad2,
    required this.border,
    required this.divider,
    required this.shadow,
    required this.glassBorder,
    required this.glassBg,
  });

  static const AppPalette light = AppPalette(
    background: Color(0xFFFAF9F6), // عاجي هادي
    surface: Colors.white,
    surfaceAlt: Color(0xFFF4F2EC),
    surfaceSunken: Color(0xFFEFEDE6),
    quranPage: Color(0xFFFBF9F3),
    textPrimary: Color(0xFF2C3333),
    textSecondary: Color(0xFF718096),
    textMuted: Color(0xFFA0AEC0),
    primary: Color(0xFF1A5F4A), // أخضر الغابة
    primaryFill: Color(0xFF1A5F4A),
    onPrimary: Colors.white,
    secondary: Color(0xFF0F3D2E),
    accent: Color(0xFFC7E8CA), // نعناعي فاتح
    gold: Color(0xFF966100),
    prayerCardGrad1: Color(0xFF1A5F4A),
    prayerCardGrad2: Color(0xFF0F3D2E),
    border: Color(0xFFE6E3DB),
    divider: Color(0x1F000000),
    shadow: Color(0x14000000),
    glassBorder: Color(0x33FFFFFF),
    glassBg: Color(0x1AFFFFFF),
  );

  static const AppPalette dark = AppPalette(
    background: Color(0xFF0F1512), // أسود بميل أخضر
    surface: Color(0xFF18211D),
    surfaceAlt: Color(0xFF212D28),
    surfaceSunken: Color(0xFF0B100E),
    quranPage: Color(0xFF1A1A1A),
    textPrimary: Color(0xFFE9EFEB),
    textSecondary: Color(0xFFA3B3AB),
    textMuted: Color(0xFF74867E),
    primary: Color(0xFF5FC9A0), // أخضر مضيء للقراءة على الغامق
    primaryFill: Color(0xFF1E6B52),
    onPrimary: Colors.white,
    secondary: Color(0xFF0F3D2E),
    accent: Color(0xFFC7E8CA),
    gold: Color(0xFFD9B65E),
    prayerCardGrad1: Color(0xFF1D5C46),
    prayerCardGrad2: Color(0xFF123A2C),
    border: Color(0xFF2A3733),
    divider: Color(0x1FFFFFFF),
    shadow: Color(0x66000000),
    glassBorder: Color(0x1FFFFFFF),
    glassBg: Color(0x14FFFFFF),
  );
}

/// ألوان التطبيق حسب الوضع الحالي.
///
/// [setDark] بتتنده مرة واحدة من الجذر لما الثيم يتغير، وباقي الشاشات
/// بتقرأ القيم وقت البناء فبتتحدث لوحدها.
class AppColors {
  AppColors._();

  static bool _isDark = false;

  static bool get isDark => _isDark;

  static void setDark(bool value) => _isDark = value;

  /// بيتنده في أول `build` لأي شاشة بتقرأ ألوان من هنا.
  ///
  /// الألوان دي قيم ثابتة، وفلاتر ما بتبنيش الشاشة تاني لما الثيم يتغير إلا لو
  /// الشاشة بتقرأ من [Theme]. السطر ده بيسجّل الشاشة مع الثيم (فبتتبني تاني
  /// لما الوضع يتغير) وبيسنك القيم مع الوضع اللي فلاتر اختاره فعلاً.
  static bool syncOf(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    setDark(dark);
    return dark;
  }

  static AppPalette get palette => _isDark ? AppPalette.dark : AppPalette.light;

  // ───────────────────────────── الألوان الثابتة (مش بتتغير) ─────────────────────────────

  /// الأخضر الأساسي للعلامة.
  static const Color brandGreen = Color(0xFF1A5F4A);
  static const Color brandGreenDark = Color(0xFF0F3D2E);
  static const Color mint = Color(0xFFC7E8CA);

  /// ذهبي الشعار والزخارف.
  static const Color goldAccent = Color(0xFFC9A84C);
  static const Color orange = Color(0xFFF8672F);
  static const Color blue = Color(0xFF00A2B5);

  // ───────────────────────────── الأسطح ─────────────────────────────

  /// خلفية الشاشات.
  static Color get background => palette.background;

  /// خلفية الكروت والصفوف والشيتس.
  static Color get surface => palette.surface;

  /// سطح ثانوي: حقول البحث، الشرائح، الأجزاء الغائرة جوه الكارت.
  static Color get surfaceAlt => palette.surfaceAlt;

  /// أغمق من [surfaceAlt]، لمسارات التقدم والخلفيات الغائرة.
  static Color get surfaceSunken => palette.surfaceSunken;

  /// ورقة صفحة المصحف.
  static Color get quranPage => palette.quranPage;

  // ───────────────────────────── النصوص ─────────────────────────────

  /// النص الأساسي.
  static Color get textDark => palette.textPrimary;

  /// النص الثانوي.
  static Color get textGrey => palette.textSecondary;

  /// نص خافت / أيقونات غير مفعّلة.
  static Color get textMuted => palette.textMuted;

  // ───────────────────────────── الهوية ─────────────────────────────

  /// الأخضر المستخدم في الأيقونات والنصوص والأشرطة.
  static Color get primary => palette.primary;

  /// الأخضر المستخدم كخلفية ممتلئة (مع [onPrimary] فوقه).
  static Color get primaryFill => palette.primaryFill;

  /// لون النص/الأيقونة فوق [primaryFill].
  static Color get onPrimary => palette.onPrimary;

  static Color get secondary => palette.secondary;

  static Color get accent => palette.accent;

  /// الذهبي للنصوص والأيقونات.
  static Color get gold => palette.gold;

  static Color get prayerCardGrad1 => palette.prayerCardGrad1;

  static Color get prayerCardGrad2 => palette.prayerCardGrad2;

  // ───────────────────────────── الخطوط والظلال ─────────────────────────────

  static Color get border => palette.border;

  static Color get divider => palette.divider;

  static Color get shadow => palette.shadow;

  static Color get glassBorder => palette.glassBorder;

  static Color get glassBg => palette.glassBg;

  // ───────────────────────────── ألوان قديمة (لسه مستخدمة) ─────────────────────────────

  static const Color primaryOld = Color(0xFF4A4039);
  static const Color accentOld = Color(0xFF8D4A1D);
  static const Color backgroundOld = Color(0xFFF7F8FF);
  static Color get quranPagesLight => quranPage;
  static const Color quranPagesDark = Color(0xFF292C31);
  static const Color darkModeSecondary = Color(0xFF443F42);
  static const Color darkPrimary = Color(0xFF11121B);
}
