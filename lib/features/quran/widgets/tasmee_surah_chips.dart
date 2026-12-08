import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:quran/quran.dart' as quran;

import '../../../core/constants/app_colors.dart';
import '../logic/tasmee_controller.dart';

/// شرايط أسماء السور فوق صفحة التسميع: كل سورة على الصفحة ليها زرار بيسمّعها
/// لوحدها ويقف عند آخر آية فيها.
///
/// مهم: GetX بيرمي «improper use of a GetX» لو الـ Obx خلص من غير ما يقرأ أي
/// observable. في أول لحظة الصفحة بتكون لسه بتتحمّل ومفيش كلمات، فكان الـ Obx
/// بيرجع SizedBox قبل ما يقرأ حاجة والتطبيق كله بيقع على الشاشة الحمرا. عشان
/// كده بنقرأ الـ observables الأول خالص، وبعدين نقرر نعرض شرايط ولا لأ.
class TasmeeSurahChips extends StatelessWidget {
  final TasmeeController tasmee;

  const TasmeeSurahChips({super.key, required this.tasmee});

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    return Obx(() {
      final playing = tasmee.playingSurah.value;
      final loaded = !tasmee.loading.value;
      if (!loaded) return const SizedBox.shrink();

      final entries = tasmee.surahsOnPage;
      if (entries.isEmpty) return const SizedBox.shrink();

      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final e in entries)
              ActionChip(
                avatar: Icon(
                  playing == e.surah
                      ? Icons.stop_circle_outlined
                      : Icons.play_circle_fill,
                  size: 18,
                  color: AppColors.primary,
                ),
                label: Text(
                  quran.getSurahNameArabic(e.surah),
                  style: const TextStyle(
                    fontFamily: 'cairo',
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                backgroundColor: playing == e.surah
                    ? AppColors.primary.withOpacity(0.15)
                    : null,
                onPressed: () => tasmee.toggleSurahAudio(e.surah),
              ),
          ],
        ),
      );
    });
  }
}
