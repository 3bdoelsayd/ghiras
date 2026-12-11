import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../logic/tasmee_controller.dart';

/// شريط «قراءة مع التصحيح» في صفحة المصحف: حالة الميك، والكلمة الصح لما
/// يغلط، وإيقاف/تشغيل، وخروج من الوضع.
///
/// نفس ألوان وطريقة كلام شريط التسميع، بس مختصر عشان النص يفضل هو الصفحة.
class ReaderCorrectionBar extends StatelessWidget {
  const ReaderCorrectionBar({
    super.key,
    required this.tasmee,
    required this.onExit,
  });

  final TasmeeController tasmee;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.quranPage,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      child: Obx(() {
        final listening = tasmee.listening.value;
        final msg = tasmee.message.value;
        final hasError = tasmee.errorPos.value != null;
        final correct = tasmee.correctWordForError;
        final title = hasError
            ? (correct.isEmpty
                ? (msg.isEmpty ? 'غلط في الكلمة' : msg)
                : 'الكلمة الصحيحة: "$correct"')
            : (msg.isEmpty ? 'قراءة مع التصحيح' : msg);
        // رسالة الخطأ نفسها فيها الكلمة الصح، فالسطر التاني بيقول المطلوب
        // بس بدل ما نكرّرها. ومن غير خطأ بنعرض الصفحة اللي المطابقة شغالة
        // عليها ورقم الكلمة اللي واقف عليها المؤشر.
        final String subtitle = hasError && correct.isNotEmpty
            ? (tasmee.audioUnavailable.value
                ? 'اقراها صح وكرّرها · الصوت مش متاح'
                : 'اقراها صح وكرّرها')
            : (tasmee.wordCount > 0
                ? 'صفحة ${tasmee.pageNumber} · الكلمة '
                    '${(tasmee.cursor.value + 1).clamp(1, tasmee.wordCount)} '
                    'من ${tasmee.wordCount}'
                : 'صفحة ${tasmee.pageNumber}');
        return Row(
          children: [
            Icon(
              listening ? Icons.mic_rounded : Icons.mic_off_rounded,
              size: 20,
              color: listening ? AppColors.primary : AppColors.textMuted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'cairo',
                      fontSize: 12.5,
                      color:
                          hasError ? Colors.redAccent[700] : AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'cairo',
                      fontSize: 11,
                      color: AppColors.textGrey,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: listening ? 'إيقاف الميكروفون' : 'ابدأ القراءة',
              icon: Icon(
                listening ? Icons.pause_circle_filled : Icons.play_circle_fill,
                size: 30,
                color: listening ? Colors.redAccent : AppColors.primary,
              ),
              onPressed: () => listening ? tasmee.stop() : tasmee.start(),
            ),
            IconButton(
              tooltip: 'خروج من وضع القراءة',
              icon: Icon(Icons.close_rounded,
                  size: 20, color: AppColors.textMuted),
              onPressed: onExit,
            ),
          ],
        );
      }),
    );
  }
}
