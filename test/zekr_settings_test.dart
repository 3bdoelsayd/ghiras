import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/reminders/models/zekr_reminder_settings.dart';

void main() {
  group('إعدادات تذكير الذكر', () {
    test('الافتراضي شغّال وتلات مرات والذكرين بس', () {
      const settings = ZekrReminderSettings.defaults();

      expect(settings.enabled, isTrue);
      expect(settings.timesPerDay, 3);
      expect(settings.times, <int>[8 * 60, 15 * 60, 22 * 60]);
      expect(settings.startMinutes, 8 * 60);
      expect(settings.endMinutes, 22 * 60);
      expect(settings.reciter, ZekrReciter.qatami);
      expect(settings.items, <ZekrItem>[
        ZekrItem.salawat,
        ZekrItem.subhanAllah,
      ]);
    });

    test('قايمة الأذكار فيها الصلاة على النبي والتسبيح بس', () {
      expect(ZekrItem.values, <ZekrItem>[
        ZekrItem.salawat,
        ZekrItem.subhanAllah,
      ]);
      expect(ZekrItem.subhanAllah.label, 'سبحان الله وبحمده');
    });

    test('الحفظ والقراءة بيرجعوا نفس الإعدادات والمواعيد', () {
      const original = ZekrReminderSettings(
        enabled: true,
        times: <int>[6 * 60 + 15, 12 * 60 + 40, 21 * 60 + 45],
        startMinutes: 6 * 60 + 15,
        endMinutes: 21 * 60 + 45,
        reciter: ZekrReciter.qatami,
        items: <ZekrItem>[ZekrItem.subhanAllah, ZekrItem.salawat],
      );

      final stored = original.toMap();
      final restored = ZekrReminderSettings.fromLookup((key) => stored[key]);

      expect(restored.enabled, original.enabled);
      expect(restored.times, original.times);
      expect(restored.timesPerDay, original.timesPerDay);
      expect(restored.startMinutes, original.startMinutes);
      expect(restored.endMinutes, original.endMinutes);
      expect(restored.reciter, original.reciter);
      expect(restored.items, original.items);
    });

    test('الإعداد القديم اللي فيه عدد وفترة بس بيتحوّل لمواعيد', () {
      final restored = ZekrReminderSettings.fromLookup(
        (key) => switch (key) {
          ZekrReminderSettings.keyTimesPerDay => 3,
          ZekrReminderSettings.keyStartMinutes => 8 * 60,
          ZekrReminderSettings.keyEndMinutes => 22 * 60,
          _ => null,
        },
      );

      expect(restored.times, <int>[8 * 60, 15 * 60, 22 * 60]);
    });

    test('المواعيد الغريبة بتترتب وبتتحصر في اليوم', () {
      final restored = ZekrReminderSettings.fromLookup(
        (key) => key == ZekrReminderSettings.keyTimes
            ? <Object>[22 * 60, -50, 8 * 60, 5000, 8 * 60, '900']
            : null,
      );

      expect(restored.times, <int>[0, 8 * 60, 15 * 60, 22 * 60, 1439]);
    });

    test('أكتر من ٢٠ موعد بيتقص', () {
      final restored = ZekrReminderSettings.fromLookup(
        (key) => key == ZekrReminderSettings.keyTimes
            ? List<int>.generate(30, (index) => index * 30)
            : null,
      );

      expect(restored.times.length, ZekrReminderSettings.maxTimesPerDay);
    });

    test('قيم مش معروفة بترجع للافتراضي من غير ما تقع', () {
      final restored = ZekrReminderSettings.fromLookup(
        (key) => switch (key) {
          ZekrReminderSettings.keyReciter => 'قارئ مش موجود',
          ZekrReminderSettings.keyItems => <String>['حاجة غريبة'],
          ZekrReminderSettings.keyTimesPerDay => 'مش رقم',
          ZekrReminderSettings.keyTimes => 'مش ليستة',
          ZekrReminderSettings.keyEnabled => 'أيوه',
          _ => null,
        },
      );

      expect(restored.reciter, ZekrReciter.qatami);
      expect(restored.items, ZekrReminderSettings.defaultItems);
      expect(restored.timesPerDay, ZekrReminderSettings.defaultTimesPerDay);
      expect(restored.times, ZekrReminderSettings.defaultTimes);
      expect(restored.enabled, isTrue);
    });

    test('اللي قفّل التذكير بنفسه بيفضل مقفول بعد التحديث', () {
      final restored = ZekrReminderSettings.fromLookup(
        (key) => key == ZekrReminderSettings.keyEnabled ? false : null,
      );

      expect(restored.enabled, isFalse);
    });

    test('أول تشغيل من غير أي إعداد محفوظ بيطلع مفعّل', () {
      final restored = ZekrReminderSettings.fromLookup((key) => null);

      expect(restored.enabled, isTrue);
      expect(restored.timesPerDay, ZekrReminderSettings.defaultTimesPerDay);
      expect(restored.times, ZekrReminderSettings.defaultTimes);
    });

    test('العدد الغريب في الإعداد القديم بيتحصر في المدى المسموح', () {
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

      expect(restored.items, <ZekrItem>[ZekrItem.salawat]);
    });
  });
}
