import 'package:flutter/material.dart';

/// إطار اسم السورة بشكل مصحف المدينة، مرسوم بالكود بدل صورة.
///
/// لماذا الرسم: صورة الـ SVG كانت بتجيب خلفية فاتحة قوية في الفاتح وأخضر
/// فاتح صارخ في الغامق، والاسم جواه مش مقروء كويس. الرسم بيدي تحكم كامل
/// في اللون والسُمك، وما بيضيفش أي أصل (صفر بايت في حجم التطبيق)، وبيطلع
/// حاد في أي مقاس.
///
/// ألوان المرجع اللي عجبه: ورق #FAF7F3 وحبر #77554B — يعني اسم بنّي دافي
/// على الورق، وزخرفة رقيقة مش شريط مليان.
class OrnateSurahFrame extends StatelessWidget {
  const OrnateSurahFrame({
    super.key,
    required this.name,
    required this.isDark,
    this.height = 24,
    this.fontSize = 11,
    this.label = '',
    this.expand = false,
  });

  final String name;
  final bool isDark;
  final double height;
  final double fontSize;
  final String label;

  /// يمدّ الإطار على عرض الصفحة (سطر اسم السورة داخل المصحف). في الهيدر
  /// يبقى بعرض اسمه فقط عشان ما يزحمش سطر الجزء.
  final bool expand;

  /// الحبر: بنّي دافي في الفاتح، عاجي في الغامق.
  static const Color inkLight = Color(0xFF77554B);
  static const Color inkDark = Color(0xFFE8E1D5);

  /// الزخرفة: ذهبي مكتوم، مش ذهبي لامع.
  static const Color ornamentLight = Color(0xFFB08D57);
  static const Color ornamentDark = Color(0xFF8C7350);

  /// تحت هذا الارتفاع تسقط الزخارف الطرفية: في ٢٤px بتتقص وبتزحم الاسم.
  static const double _ornamentMinHeight = 30;

  @override
  Widget build(BuildContext context) {
    final ink = isDark ? inkDark : inkLight;
    final ornament = isDark ? ornamentDark : ornamentLight;
    final withOrnaments = height >= _ornamentMinHeight;

    return SizedBox(
      height: height,
      width: expand ? double.infinity : null,
      child: CustomPaint(
        painter: _FramePainter(
          color: ornament,
          withOrnaments: withOrnaments,
          strokeWidth: withOrnaments ? 1.1 : 1.0,
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: withOrnaments ? height * 0.95 : 12,
            ),
            child: Text(
              '$label$name',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'cairo',
                fontSize: fontSize,
                fontWeight: FontWeight.bold,
                height: 1.0,
                color: ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  _FramePainter({
    required this.color,
    required this.withOrnaments,
    required this.strokeWidth,
  });

  final Color color;
  final bool withOrnaments;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    const inset = 0.5;
    final outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(inset, inset, size.width - inset * 2, size.height - inset * 2),
      Radius.circular(size.height * 0.22),
    );
    canvas.drawRRect(outer, paint);

    // خط داخلي رقيق — يعطي إحساس الإطار المزدوج في المصحف.
    final innerInset = size.height * 0.16;
    final inner = RRect.fromRectAndRadius(
      Rect.fromLTWH(innerInset, innerInset, size.width - innerInset * 2,
          size.height - innerInset * 2),
      Radius.circular(size.height * 0.14),
    );
    canvas.drawRRect(
      inner,
      Paint()
        ..color = color.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 0.7,
    );

    if (!withOrnaments) return;

    // زخرفة طرفية: معيّن صغير + شعبتان، على الطرفين.
    final r = size.height * 0.13;
    for (final cx in [size.height * 0.5, size.width - size.height * 0.5]) {
      final cy = size.height / 2;
      final diamond = Path()
        ..moveTo(cx, cy - r)
        ..lineTo(cx + r, cy)
        ..lineTo(cx, cy + r)
        ..lineTo(cx - r, cy)
        ..close();
      canvas.drawPath(diamond, paint);
      final dot = Paint()..color = color.withValues(alpha: 0.75);
      canvas.drawCircle(Offset(cx, cy), r * 0.22, dot);
      // شعبتان صغيرتان فوق وتحت المعيّن.
      final fork = size.height * 0.20;
      canvas.drawLine(
          Offset(cx, cy - r * 1.25), Offset(cx, cy - r * 1.25 - fork), paint);
      canvas.drawLine(
          Offset(cx, cy + r * 1.25), Offset(cx, cy + r * 1.25 + fork), paint);
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.color != color ||
      old.withOrnaments != withOrnaments ||
      old.strokeWidth != strokeWidth;
}
