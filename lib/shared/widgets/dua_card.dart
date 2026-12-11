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
class DuaCardDialog extends StatelessWidget {
  const DuaCardDialog({super.key});

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
              child: _DuaBody(onClose: () => Navigator.of(context).pop()),
            ),
            Divider(height: 1, color: AppColors.divider),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'تمام',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.primary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
