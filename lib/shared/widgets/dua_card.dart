import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

/// كارت دعاء خفيف: بيتعرض في الإعدادات، وبيظهر لوحده كل ١٠ فتحات للتطبيق.
///
/// مفيش فيه أي أسماء ولا أزرار غير الإغلاق: مجرد دعاء بيعدّي.
class DuaCard extends StatelessWidget {
  const DuaCard({super.key, this.onClose});

  /// لو موجودة، بيظهر زرار إغلاق (في النافذة اللي بتظهر لوحدها).
  final VoidCallback? onClose;

  /// نص الدعاء بالحرف، زي ما اتطلب.
  static const String text =
      'اللهم اغفر لمن سعى في هذا العمل، وبارك له في عمره وعمله، واجعله صدقة جارية له.';

  /// بتعرض الكارت في نافذة، وبتتقفل بزرار الإغلاق أو باللمس برّه.
  static Future<void> show(BuildContext context) => showDialog<void>(
        context: context,
        builder: (_) => const DuaCardDialog(),
      );

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border.withOpacity(0.6)),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: _DuaBody(onClose: onClose),
    );
  }
}

/// السطر اللي جواه: أيقونة، الدعاء، وزرار إغلاق لو مطلوب.
class _DuaBody extends StatelessWidget {
  const _DuaBody({this.onClose});

  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(Icons.favorite_rounded,
              size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            DuaCard.text,
            style: TextStyle(
              fontFamily: 'Cairo',
              fontSize: 14,
              height: 1.8,
              color: AppColors.textDark,
            ),
          ),
        ),
        if (onClose != null)
          IconButton(
            onPressed: onClose,
            tooltip: 'إغلاق',
            icon: Icon(Icons.close_rounded,
                size: 20, color: AppColors.textGrey),
          ),
      ],
    );
  }
}

/// النافذة اللي بتظهر لوحدها كل ١٠ فتحات.
///
/// كارت في وسط الشاشة بعرض محدود: أيقونة فوق، الدعاء في النص، X في الركن،
/// وزرار «تمام» مليان جوه الكارت.
class DuaCardDialog extends StatelessWidget {
  const DuaCardDialog({super.key});

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 22),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.favorite_rounded,
                      size: 34, color: AppColors.primary),
                  const SizedBox(height: 16),
                  Text(
                    DuaCard.text,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 16,
                      height: 1.9,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'تمام',
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 2,
              left: 2,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                tooltip: 'إغلاق',
                icon: Icon(Icons.close_rounded,
                    size: 20, color: AppColors.textGrey),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
