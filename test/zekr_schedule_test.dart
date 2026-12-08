import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/reminders/logic/zekr_schedule.dart';
import 'package:ghiras/features/reminders/models/zekr_reminder_settings.dart';

void main() {
  group('مواعيد تذكير الذكر', () {
    test('الافتراضي: خمس مرات من ٨ الصبح لـ ١٠ بالليل', () {
      const settings = ZekrReminderSettings.defaults();

      expect(
        zekrSlotMinutes(settings),
        <int>[8 * 60, 11 * 60 + 30, 15 * 60, 18 * 60 + 30, 22 * 60],
      );
    });

    test('مرة واحدة في اليوم بتقع في نص الفترة', () {
      const settings = ZekrReminderSettings.defaults();
      final single = settings.copyWith(timesPerDay: 1);

      expect(zekrSlotMinutes(single), <int>[15 * 60]);
    });

    test('الأذكار بتتدور على المرات بالترتيب', () {
      const settings = ZekrReminderSettings.defaults();
      final slots = buildZekrSlots(settings);

      expect(
        slots.map((slot) => slot.item).toList(),
        <ZekrItem>[
          ZekrItem.salawat,
          ZekrItem.subhanAllah,
          ZekrItem.alhamdulillah,
          ZekrItem.laIlahaIllaAllah,
          ZekrItem.allahuAkbar,
        ],
      );
    });

    test('لو الأذكار أقل من المرات بترجع تتكرر من الأول', () {
      const settings = ZekrReminderSettings.defaults();
      final two = settings.copyWith(
        timesPerDay: 4,
        items: <ZekrItem>[ZekrItem.salawat, ZekrItem.subhanAllah],
      );

      expect(
        buildZekrSlots(two).map((slot) => slot.item).toList(),
        <ZekrItem>[
          ZekrItem.salawat,
          ZekrItem.subhanAllah,
          ZekrItem.salawat,
          ZekrItem.subhanAllah,
        ],
      );
    });

    test('العدد بيتحصر بين ١ و ٢٠', () {
      const settings = ZekrReminderSettings.defaults();

      expect(zekrSlotMinutes(settings.copyWith(timesPerDay: 0)).length, 1);
      expect(zekrSlotMinutes(settings.copyWith(timesPerDay: -5)).length, 1);
      expect(zekrSlotMinutes(settings.copyWith(timesPerDay: 50)).length, 20);
    });

    test('فترة فاضية أو مقلوبة ما بتطلعش مواعيد برة اليوم', () {
      const settings = ZekrReminderSettings.defaults();

      for (final broken in <ZekrReminderSettings>[
        settings.copyWith(startMinutes: 600, endMinutes: 600),
        settings.copyWith(startMinutes: 900, endMinutes: 300),
        settings.copyWith(startMinutes: -100, endMinutes: 5000),
      ]) {
        final minutes = zekrSlotMinutes(broken);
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
      expect(zekrSlotForMinuteOfDay(settings, 11 * 60 + 29).index, 0);
      expect(zekrSlotForMinuteOfDay(settings, 11 * 60 + 30).index, 1);
      expect(zekrSlotForMinuteOfDay(settings, 23 * 60 + 59).index, 4);
    });

    test('الويدجت بتعرض الصلاة على النبي لو التذكير مقفول', () {
      const settings = ZekrReminderSettings.defaults();

      expect(
        zekrTextForMinuteOfDay(settings, 11 * 60 + 30),
        ZekrItem.salawat.widgetText,
      );
      expect(
        zekrTextForMinuteOfDay(settings.copyWith(enabled: true), 11 * 60 + 30),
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
