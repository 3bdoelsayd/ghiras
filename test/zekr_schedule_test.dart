import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/reminders/logic/zekr_schedule.dart';
import 'package:ghiras/features/reminders/models/zekr_reminder_settings.dart';

void main() {
  group('مواعيد تذكير الذكر', () {
    test('الافتراضي: تلات مرات من ٨ الصبح لـ ١٠ بالليل', () {
      const settings = ZekrReminderSettings.defaults();

      expect(zekrSlotMinutes(settings), <int>[8 * 60, 15 * 60, 22 * 60]);
      expect(buildZekrSlots(settings).length, 3);
    });

    test('المواعيد المحفوظة هي اللي بتتحسب، مش التوزيع', () {
      const settings = ZekrReminderSettings(
        enabled: true,
        times: <int>[7 * 60, 7 * 60 + 30, 23 * 60],
        startMinutes: 8 * 60,
        endMinutes: 22 * 60,
        reciter: ZekrReciter.qatami,
        items: <ZekrItem>[ZekrItem.salawat, ZekrItem.subhanAllah],
      );

      expect(zekrSlotMinutes(settings), <int>[7 * 60, 7 * 60 + 30, 23 * 60]);
    });

    test('تغيير وقت تذكير واحد بيسيب الباقي زي ما هو', () {
      const settings = ZekrReminderSettings.defaults();

      expect(
        zekrTimesWithSlot(settings, 1, 18 * 60),
        <int>[8 * 60, 18 * 60, 22 * 60],
      );
      // نفس وقت تذكير تاني = تذكير واحد، عشان مايبقاش فيه إشعارين في نفس اللحظة
      expect(
        zekrTimesWithSlot(settings, 1, 8 * 60),
        <int>[8 * 60, 22 * 60],
      );
    });

    test('وقت برة اليوم بيتحصر', () {
      const settings = ZekrReminderSettings.defaults();

      expect(
        zekrTimesWithSlot(settings, 0, 5000),
        <int>[15 * 60, 22 * 60, 1439],
      );
    });

    test('التذكير الجديد بيقع في أكبر فجوة والمواعيد القديمة بتفضل', () {
      const settings = ZekrReminderSettings.defaults();
      // أكبر فجوة بين ٨ و ١٥ زي اللي بين ١٥ و ٢٢، فالجدید بيقع في الأولى
      expect(
        zekrTimesWithExtraSlot(settings),
        <int>[8 * 60, 11 * 60 + 30, 15 * 60, 22 * 60],
      );
      // بعد ما اتشال ١٥، الفجوة كلها بين ٨ و ٢٢
      final two = settings.copyWith(times: <int>[8 * 60, 22 * 60]);
      expect(zekrTimesWithExtraSlot(two), <int>[8 * 60, 15 * 60, 22 * 60]);
    });

    test('التذكير الجديد ما بيتعداش ٢٠', () {
      final settings = ZekrReminderSettings.defaults().copyWith(
        times: List<int>.generate(20, (index) => index * 30),
      );

      expect(
        zekrTimesWithExtraSlot(settings).length,
        ZekrReminderSettings.maxTimesPerDay,
      );
    });

    test('الأذكار بتتدور على المرات بالترتيب', () {
      const settings = ZekrReminderSettings.defaults();

      expect(
        buildZekrSlots(settings).map((slot) => slot.item).toList(),
        <ZekrItem>[
          ZekrItem.salawat,
          ZekrItem.subhanAllah,
          ZekrItem.salawat,
        ],
      );
    });

    test('لو ذكر واحد بس شغال بيتكرر على كل المرات', () {
      final settings = ZekrReminderSettings.defaults()
          .copyWith(items: <ZekrItem>[ZekrItem.subhanAllah]);

      expect(
        buildZekrSlots(settings).map((slot) => slot.item).toSet(),
        <ZekrItem>{ZekrItem.subhanAllah},
      );
    });

    test('قايمة مواعيد فاضية بترجع لتوزيع على الفترة', () {
      // مش المفروض توصل هنا، بس لو حصل بنسيب تذكير واحد في نص الفترة
      // بدل ما التذكير يقف خالص.
      final empty = ZekrReminderSettings.defaults()
          .copyWith(times: const <int>[]);

      expect(zekrSlotMinutes(empty), <int>[15 * 60]);
    });

    test('فترة فاضية أو مقلوبة ما بتطلعش مواعيد برة اليوم', () {
      final empty = ZekrReminderSettings.defaults()
          .copyWith(times: const <int>[], startMinutes: 600, endMinutes: 600);
      final flipped = ZekrReminderSettings.defaults()
          .copyWith(times: const <int>[], startMinutes: 900, endMinutes: 300);
      final wide = ZekrReminderSettings.defaults()
          .copyWith(times: const <int>[], startMinutes: -100, endMinutes: 5000);

      for (final settings in <ZekrReminderSettings>[empty, flipped, wide]) {
        final minutes = zekrSlotMinutes(settings);
        expect(minutes, isNotEmpty);
        for (final minute in minutes) {
          expect(minute, greaterThanOrEqualTo(0));
          expect(minute, lessThanOrEqualTo(24 * 60 - 1));
        }
      }
    });

    test('التذكير الحالي هو آخر واحد فات', () {
      const settings = ZekrReminderSettings.defaults();

      expect(zekrSlotForMinuteOfDay(settings, 100).index, 0);
      expect(zekrSlotForMinuteOfDay(settings, 15 * 60 - 1).index, 0);
      expect(zekrSlotForMinuteOfDay(settings, 15 * 60).index, 1);
      expect(zekrSlotForMinuteOfDay(settings, 23 * 60 + 59).index, 2);
    });

    test('الويدجت بتعرض الصلاة على النبي لو التذكير مقفول', () {
      final off = ZekrReminderSettings.defaults().copyWith(enabled: false);

      expect(
        zekrTextForMinuteOfDay(off, 15 * 60),
        ZekrItem.salawat.widgetText,
      );
      expect(
        zekrTextForMinuteOfDay(ZekrReminderSettings.defaults(), 15 * 60),
        ZekrItem.subhanAllah.widgetText,
      );
    });

    test('معرّفات الإشعارات في حيّز فاضي ومش متكررة', () {
      final ids = allZekrNotificationIds;

      expect(ids.length, ZekrReminderSettings.maxTimesPerDay);
      expect(ids.toSet().length, ids.length);
      expect(ids.first, zekrFirstNotificationId);
      expect(ids.contains(zekrTestNotificationId), isFalse);
      // التذكيرات اليومية والأسبوعية في التطبيق بتستخدم 0-4
      for (final id in ids) {
        expect(id, greaterThan(4));
      }
      expect(zekrNotificationId(0), zekrFirstNotificationId);
    });
  });
}
