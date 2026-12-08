import '../models/zekr_reminder_settings.dart';

/// أول معرّف إشعار محجوز لتذكير الذكر. التطبيق بيستخدم 0-4 للتذكيرات
/// اليومية والأسبوعية، والأذان بيستخدم أرقام تانية، فالحيّز ده فاضي.
const int zekrFirstNotificationId = 600;

/// معرّف إشعار تجربة "جرّب دلوقتي".
const int zekrTestNotificationId = 699;

int zekrNotificationId(int slotIndex) => zekrFirstNotificationId + slotIndex;

/// كل المعرّفات اللي لازم تتلغي قبل ما نعيد الجدولة.
List<int> get allZekrNotificationIds => List<int>.generate(
      ZekrReminderSettings.maxTimesPerDay,
      (index) => zekrFirstNotificationId + index,
    );

/// تذكير واحد في اليوم: الساعة كام، وأنهي ذكر.
class ZekrSlot {
  const ZekrSlot({
    required this.index,
    required this.minuteOfDay,
    required this.item,
  });

  final int index;

  /// الدقيقة من نص الليل.
  final int minuteOfDay;
  final ZekrItem item;

  int get hour => minuteOfDay ~/ 60;
  int get minute => minuteOfDay % 60;

  @override
  String toString() => 'ZekrSlot($index, $hour:$minute, ${item.id})';

  @override
  bool operator ==(Object other) =>
      other is ZekrSlot &&
      other.index == index &&
      other.minuteOfDay == minuteOfDay &&
      other.item == item;

  @override
  int get hashCode => Object.hash(index, minuteOfDay, item);
}

/// مواعيد التذكير في اليوم، متوزعة بالتساوي على الفترة اللي اختارها.
///
/// آخر تذكير بيقع على آخر الفترة بالظبط، وأول واحد على أولها. لو المستخدم
/// طالب تذكير واحد بس، بيقع في نص الفترة.
List<int> zekrSlotMinutes(ZekrReminderSettings settings) {
  final count =
      settings.timesPerDay.clamp(ZekrReminderSettings.minTimesPerDay, ZekrReminderSettings.maxTimesPerDay);
  final start = settings.startMinutes.clamp(0, 24 * 60 - 1);
  final end = settings.endMinutes.clamp(start, 24 * 60 - 1);
  final span = end - start;

  if (count == 1) {
    return <int>[start + span ~/ 2];
  }
  return <int>[
    for (var i = 0; i < count; i++) start + (span * i) ~/ (count - 1),
  ];
}

/// التذكيرات كاملة: الساعة والذكر بتاعها، والأذكار بتتدور بالترتيب.
List<ZekrSlot> buildZekrSlots(ZekrReminderSettings settings) {
  final items = settings.items.isEmpty
      ? ZekrReminderSettings.defaultItems
      : settings.items;
  final minutes = zekrSlotMinutes(settings);
  return <ZekrSlot>[
    for (var i = 0; i < minutes.length; i++)
      ZekrSlot(
        index: i,
        minuteOfDay: minutes[i],
        item: items[i % items.length],
      ),
  ];
}

/// التذكير اللي شغال دلوقتي: آخر تذكير فات، ولو اليوم لسه ما بدأش، أول واحد.
ZekrSlot zekrSlotForMinuteOfDay(ZekrReminderSettings settings, int minuteOfDay) {
  final slots = buildZekrSlots(settings);
  var current = slots.first;
  for (final slot in slots) {
    if (minuteOfDay >= slot.minuteOfDay) current = slot;
  }
  return current;
}

/// النص اللي الويدجت بتعرضه دلوقتي.
String zekrTextForMinuteOfDay(
  ZekrReminderSettings settings,
  int minuteOfDay,
) {
  if (!settings.enabled) {
    return ZekrItem.salawat.widgetText;
  }
  return zekrSlotForMinuteOfDay(settings, minuteOfDay).item.widgetText;
}
