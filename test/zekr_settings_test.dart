import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/reminders/models/zekr_reminder_settings.dart';

void main() {
  group('إعدادات تذكير الذكر', () {
    test('الافتراضي مقفول وخمس مرات وكل الأذكار', () {
      const settings = ZekrReminderSettings.defaults();

      expect(settings.enabled, isFalse);
      expect(settings.timesPerDay, 5);
      expect(settings.startMinutes, 8 * 60);
      expect(settings.endMinutes, 22 * 60);
      expect(settings.reciter, ZekrReciter.faresAbbad);
      expect(settings.items.length, ZekrItem.values.length);
    });

    test('الحفظ والقراءة بيرجعوا نفس الإعدادات', () {
      const original = ZekrReminderSettings(
        enabled: true,
        timesPerDay: 7,
        startMinutes: 6 * 60 + 15,
        endMinutes: 21 * 60 + 45,
        reciter: ZekrReciter.misharyRashid,
        items: <ZekrItem>[ZekrItem.allahuAkbar, ZekrItem.salawat],
      );

      final stored = original.toMap();
      final restored =
          ZekrReminderSettings.fromLookup((key) => stored[key]);

      expect(restored.enabled, original.enabled);
      expect(restored.timesPerDay, original.timesPerDay);
      expect(restored.startMinutes, original.startMinutes);
      expect(restored.endMinutes, original.endMinutes);
      expect(restored.reciter, original.reciter);
      expect(restored.items, original.items);
    });

    test('قيم مش معروفة بترجع للافتراضي من غير ما تقع', () {
      final restored = ZekrReminderSettings.fromLookup(
        (key) => switch (key) {
          ZekrReminderSettings.keyReciter => 'قارئ مش موجود',
          ZekrReminderSettings.keyItems => <String>['حاجة غريبة'],
          ZekrReminderSettings.keyTimesPerDay => 'مش رقم',
          ZekrReminderSettings.keyEnabled => 'أيوه',
          _ => null,
        },
      );

      expect(restored.reciter, ZekrReciter.faresAbbad);
      expect(restored.items, ZekrReminderSettings.defaultItems);
      expect(restored.timesPerDay, ZekrReminderSettings.defaultTimesPerDay);
      expect(restored.enabled, isFalse);
    });

    test('العدد الغريب بيتحصر في المدى المسموح', () {
      final low = ZekrReminderSettings.fromLookup(
        (key) => key == ZekrReminderSettings.keyTimesPerDay ? -3 : null,
      );
      final high = ZekrReminderSettings.fromLookup(
        (key) => key == ZekrReminderSettings.keyTimesPerDay ? 99 : null,
      );

      expect(low.timesPerDay, ZekrReminderSettings.minTimesPerDay);
      expect(high.timesPerDay, ZekrReminderSettings.maxTimesPerDay);
    });

    test('الأذكار المكررة في الحفظ بتتقري مرة واحدة', () {
      final restored = ZekrReminderSettings.fromLookup(
        (key) => key == ZekrReminderSettings.keyItems
            ? <String>['salawat', 'salawat', 'allahu_akbar']
            : null,
      );

      expect(restored.items, <ZekrItem>[ZekrItem.salawat, ZekrItem.allahuAkbar]);
    });
  });
}
