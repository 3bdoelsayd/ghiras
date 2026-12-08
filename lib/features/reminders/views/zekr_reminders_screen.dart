import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/constants/app_colors.dart';
import '../logic/zekr_audio.dart';
import '../logic/zekr_reminder_controller.dart';
import '../logic/zekr_schedule.dart';
import '../models/zekr_reminder_settings.dart';

/// شاشة تذكير الذكر: الصلاة على النبي والتسبيحات، بعدد مرات ووقت وقارئ.
class ZekrRemindersScreen extends StatelessWidget {
  const ZekrRemindersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = Get.put(ZekrReminderController());

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              color: AppColors.textDark),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'تذكير الذكر',
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 22,
            fontFamily: 'Cairo',
            color: AppColors.textDark,
          ),
        ),
      ),
      body: Obx(() {
        final settings = controller.settings.value;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _card([
              SwitchListTile(
                secondary: _iconBubble(
                    Icons.notifications_active_rounded, AppColors.primary),
                title: Text(
                  'تذكير بالصلاة على النبي والتسبيح',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textDark,
                  ),
                ),
                subtitle: Text(
                  'الإشعار يظهر والصوت يشتغل لوحده',
                  style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    color: AppColors.textGrey,
                  ),
                ),
                value: settings.enabled,
                activeThumbColor: AppColors.primary,
                onChanged: controller.toggleEnabled,
              ),
            ]),
            if (settings.enabled) ...[
              _sectionTitle('عدد المرات في اليوم'),
              _card([
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _stepButton(
                        icon: Icons.remove_rounded,
                        onTap: settings.timesPerDay >
                                ZekrReminderSettings.minTimesPerDay
                            ? () => controller
                                .setTimesPerDay(settings.timesPerDay - 1)
                            : null,
                      ),
                      Column(
                        children: [
                          Text(
                            _arabicDigits('${settings.timesPerDay}'),
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: AppColors.primary,
                            ),
                          ),
                          Text(
                            settings.timesPerDay == 1 ? 'مرة' : 'مرات',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12,
                              color: AppColors.textGrey,
                            ),
                          ),
                        ],
                      ),
                      _stepButton(
                        icon: Icons.add_rounded,
                        onTap: settings.timesPerDay <
                                ZekrReminderSettings.maxTimesPerDay
                            ? () => controller
                                .setTimesPerDay(settings.timesPerDay + 1)
                            : null,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1, indent: 50),
                _timeTile(
                  context: context,
                  title: 'من الساعة',
                  minutes: settings.startMinutes,
                  onPicked: (minutes) =>
                      controller.setWindow(startMinutes: minutes),
                ),
                const Divider(height: 1, indent: 50),
                _timeTile(
                  context: context,
                  title: 'لحد الساعة',
                  minutes: settings.endMinutes,
                  onPicked: (minutes) =>
                      controller.setWindow(endMinutes: minutes),
                ),
              ]),
              _sectionTitle('مواعيد اليوم'),
              _card([
                Padding(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final slot in buildZekrSlots(settings))
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${_clock(slot.minuteOfDay)} · ${slot.item.label}',
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ]),
              _sectionTitle('القارئ'),
              _card([
                for (final reciter in ZekrReciter.values) ...[
                  RadioListTile<ZekrReciter>(
                    value: reciter,
                    // ignore: deprecated_member_use
                    groupValue: settings.reciter,
                    activeColor: AppColors.primary,
                    title: Text(
                      reciter.label,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        color: AppColors.textDark,
                      ),
                    ),
                    // ignore: deprecated_member_use
                    onChanged: (value) {
                      if (value != null) controller.setReciter(value);
                    },
                  ),
                  if (reciter != ZekrReciter.values.last)
                    const Divider(height: 1, indent: 50),
                ],
              ]),
              _sectionTitle('الأذكار'),
              _card([
                for (final item in ZekrItem.values) ...[
                  CheckboxListTile(
                    value: settings.items.contains(item),
                    activeColor: AppColors.primary,
                    title: Text(
                      item.label,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 14,
                        color: AppColors.textDark,
                      ),
                    ),
                    subtitle: Text(
                      item.body,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        color: AppColors.textGrey,
                      ),
                    ),
                    onChanged: (value) =>
                        controller.toggleItem(item, value ?? false),
                  ),
                  if (item != ZekrItem.values.last)
                    const Divider(height: 1, indent: 50),
                ],
              ]),
              Padding(
                padding: const EdgeInsets.only(top: 20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: controller.previewNow,
                    icon: const Icon(Icons.play_circle_fill_rounded),
                    label: const Text(
                      'جرّب التذكير دلوقتي',
                      style: TextStyle(
                          fontFamily: 'Cairo', fontWeight: FontWeight.bold),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.onPrimary,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                  ),
                ),
              ),
              if (!ZekrAudio.hasAnyBundledSound)
                Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 24),
                  child: Text(
                    'صوت القارئ لسه مش متضمّن في التطبيق، فالتذكير دلوقتي بينزل '
                    'بنغمة الإشعار. لما ملفات الصوت تتحط في res/raw هيشتغل '
                    'لوحده من غير أي تعديل تاني.',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 12,
                      height: 1.6,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
            ],
          ],
        );
      }),
    );
  }

  /// الكارت Material مش Container، عشان الـ ListTile جواها ترسم اللمسة
  /// (ink splash) بتاعتها بدل ما تختفي تحت خلفية الكارت.
  Widget _card(List<Widget> children) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppColors.border),
        ),
        child: Column(children: children),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, top: 18),
      child: Text(
        title,
        textAlign: TextAlign.right,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w900,
          color: AppColors.primary,
          fontFamily: 'Cairo',
        ),
      ),
    );
  }

  Widget _iconBubble(IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: color, size: 24),
    );
  }

  Widget _stepButton({required IconData icon, VoidCallback? onTap}) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: enabled
              ? AppColors.primary.withValues(alpha: 0.08)
              : AppColors.surfaceAlt,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          icon,
          color: enabled ? AppColors.primary : AppColors.textMuted,
        ),
      ),
    );
  }

  Widget _timeTile({
    required BuildContext context,
    required String title,
    required int minutes,
    required ValueChanged<int> onPicked,
  }) {
    return ListTile(
      title: Text(
        title,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 14,
          color: AppColors.textDark,
        ),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          _clock(minutes),
          style: TextStyle(
            color: AppColors.primary,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cairo',
          ),
        ),
      ),
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
        );
        if (picked != null) {
          onPicked(picked.hour * 60 + picked.minute);
        }
      },
    );
  }

  static String _clock(int minutes) {
    final hour24 = minutes ~/ 60;
    final minute = minutes % 60;
    final hour12 = hour24 > 12 ? hour24 - 12 : (hour24 == 0 ? 12 : hour24);
    final period = hour24 >= 12 ? 'م' : 'ص';
    final text =
        '${hour12.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')} $period';
    return _arabicDigits(text);
  }

  static String _arabicDigits(String value) {
    const western = '0123456789';
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final buffer = StringBuffer();
    for (final char in value.split('')) {
      final index = western.indexOf(char);
      buffer.write(index == -1 ? char : arabic[index]);
    }
    return buffer.toString();
  }
}
