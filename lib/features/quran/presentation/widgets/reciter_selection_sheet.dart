import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../data/reciters_data.dart';
import '../../logic/intelligent_comparison_controller.dart';
import '../../logic/reciter_audio_controller.dart';
import '../../../../core/constants/app_colors.dart';

/// شاشة اختيار القارئ المرجعي للمقارنة
class ReciterSelectionBottomSheet extends StatelessWidget {
  const ReciterSelectionBottomSheet({super.key});

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    final comparisonController = Get.find<IntelligentComparisonController>();
    final audioController = Get.find<ReciterAudioController>();

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.teal.shade700, Colors.teal.shade500],
              ),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Row(
              children: [
                const Icon(Icons.record_voice_over, color: Colors.white),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'اختر القارئ المرجعي',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Get.back(),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ],
            ),
          ),

          // Switch للتفعيل/الإيقاف
          Obx(() => SwitchListTile(
                title: const Text(
                  'تفعيل المقارنة مع القارئ',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text('قارن نطقك مع القارئ المرجعي'),
                value: comparisonController.comparisonEnabled.value,
                onChanged: (val) {
                  comparisonController.toggleComparison(val);
                },
                activeColor: Colors.teal,
              )),

          const Divider(),

          // قائمة القراء
          Expanded(
            child: ListView.builder(
              itemCount: availableReciters.length,
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemBuilder: (context, index) {
                final reciter = availableReciters[index];
                return Obx(() {
                  final isSelected = comparisonController.selectedReciter.value?.id == reciter.id;

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isSelected ? Colors.teal : AppColors.surfaceAlt,
                      child: Icon(
                        isSelected ? Icons.check : Icons.person,
                        color: isSelected ? Colors.white : AppColors.textGrey,
                      ),
                    ),
                    title: Text(
                      reciter.nameAr,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        color: isSelected ? Colors.teal : AppColors.textDark,
                      ),
                    ),
                    subtitle: Text(
                      reciter.name,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textGrey,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // زر تشغيل عينة
                        Obx(() {
                          final isPlaying = audioController.isPlaying.value &&
                              audioController.currentReciter.value?.id == reciter.id;

                          return IconButton(
                            onPressed: () async {
                              if (isPlaying) {
                                await audioController.pause();
                              } else {
                                // تشغيل الفاتحة كعينة (سورة 1، آية 1)
                                await audioController.playAyah(1, 1, reciter: reciter);
                              }
                            },
                            icon: Icon(
                              isPlaying ? Icons.pause_circle : Icons.play_circle,
                              color: Colors.teal,
                              size: 32,
                            ),
                          );
                        }),

                        if (isSelected)
                          const Icon(Icons.check_circle, color: Colors.teal),
                      ],
                    ),
                    onTap: () {
                      comparisonController.selectReciter(reciter);
                      if (!comparisonController.comparisonEnabled.value) {
                        comparisonController.toggleComparison(true);
                      }
                    },
                  );
                });
              },
            ),
          ),

          // Footer مع الملاحظات
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.isDark ? const Color(0xFF3A2E14) : Colors.amber.shade50,
              border: Border(top: BorderSide(color: AppColors.border)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.amber, size: 20),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'اضغط ▶️ لسماع عينة من القارئ',
                    style: TextStyle(fontSize: 13, color: AppColors.textGrey),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static void show() {
    Get.bottomSheet(
      const ReciterSelectionBottomSheet(),
      isScrollControlled: true,
      enableDrag: true,
    );
  }
}
