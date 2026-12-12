import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

import '../../core/constants/app_colors.dart';

/// كارت «الجديد في التحديث»: بيظهر مرة واحدة أول ما يفتح التطبيق بعد ما رقم
/// النسخة يتغير. بيتخزن في Hive عشان ما يظهرش تاني لنفس النسخة.
class WhatsNew {
  const WhatsNew._();

  /// مفتاح Hive لآخر نسخة اتفرّج عليها المستخدم.
  static const String storageKey = 'whats_new_seen_version';

  /// النسخة اللي الكارت بيتكلم عنها.
  static const String version = '2.0.0';

  /// السطور اللي بتتعرض. مكتوبة من اللي اتضاف فعلاً في ٢.٠.٠.
  static const List<String> items = <String>[
    'التسميع: بتقرا والتطبيق بيسمعك. الكلمة الغلط بتتحمر وتسمع نطقها الصح، '
        'والمؤشر ماشي معاك كلمة بكلمة وبيقف لو سكت.',
    'الإحصائيات: ختماتك والصفحات اللي قريتها والآيات اللي علّمت عليها، '
        'بأرقام حقيقية.',
    'ويدجت الشاشة الرئيسية (أندرويد): المواقيت والعد التنازلي وآية اليوم '
        'والأذكار من غير ما تفتح التطبيق.',
    'الإشعارات بقت أحسن: التطبيق ما بيقفش لو حصلت مشكلة فيها، ولو مقفولة '
        'من النظام بيقولك ويديك زرار تفتحها.',
  ];

  /// هل الكارت مستحق في الفتحة دي؟ بيتقارن رقم النسخة الحالي بالمخزّن.
  static bool isDue([Box? box]) {
    final b = box ?? Hive.box('settings');
    final seen = b.get(storageKey)?.toString() ?? '';
    return seen != version;
  }

  /// بيتنادى لما المستخدم يدوس «تمام»: ما يظهرش تاني لنفس النسخة.
  static Future<void> markSeen([Box? box]) async {
    final b = box ?? Hive.box('settings');
    await b.put(storageKey, version);
  }

  /// بيعرض الكارت لو مستحق. بيرجع true لو اتعرض.
  static Future<bool> showIfDue(BuildContext context) async {
    if (!isDue()) return false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const WhatsNewCard(),
    );
    await markSeen();
    return true;
  }
}

/// الكارت: الشخصية الواقفة فوق، وبتتكلم في فقاعة حوار جوها الجديد،
/// وزرار «تمام» تحت.
class WhatsNewCard extends StatelessWidget {
  const WhatsNewCard({super.key, this.character});

  /// صورة الشخصية. الافتراضي أصل الترحيب نفسه؛ الاختبارات بتمرر ملف مباشر
  /// عشان تقدر ترسم الكارت للعرض.
  final ImageProvider? character;

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // الفقاعة فوق: سطر واحد وأربع نقط.
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border.withOpacity(0.7)),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadow,
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'التحديث ده فيه حاجات جديدة ليك:',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14.5,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 10),
                  for (final item in WhatsNew.items) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 7),
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: AppColors.gold,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            item,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 13,
                              height: 1.65,
                              color: AppColors.textDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
            // ذيل الفقاعة: مثلث نازل على الشخصية اللي تحتها.
            CustomPaint(
              size: const Size(26, 14),
              painter: _BubbleTailPainter(
                color: AppColors.surface,
                pointsUp: false,
              ),
            ),
            // الشخصية تحت الفقاعة، بجسمها كامل، أكبر شوية من قبل.
            Image(
              image: character ??
                  const AssetImage(
                      'assets/onboarding/pose_young_phone_tasmee.webp'),
              height: 260,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryFill,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text(
                  'تمام',
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 15,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'هيظهر تاني بس لما ينزل تحديث جديد',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11,
                  color: AppColors.textGrey,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// مثلث الفقاعة، بيتفتح لبره عند الشخصية.
class _BubbleTailPainter extends CustomPainter {
  const _BubbleTailPainter({required this.color, this.pointsUp = true});

  final Color color;

  /// true: المثلث بيطلع لفوق (الفقاعة تحت الشخصية)، false: بينزل لتحت.
  final bool pointsUp;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = pointsUp
        ? (Path()
          ..moveTo(size.width / 2, 0)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close())
        : (Path()
          ..moveTo(0, 0)
          ..lineTo(size.width, 0)
          ..lineTo(size.width / 2, size.height)
          ..close());
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BubbleTailPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.pointsUp != pointsUp;
}
