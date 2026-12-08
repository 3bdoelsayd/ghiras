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

/// مواعيد التذكير في اليوم.
///
/// المواعيد المحفوظة هي الأصل: المستخدم بيظبط كل موعد لوحده. لو مفيش مواعيد
/// محفوظة (إعداد قديم أو قايمة فاضية) بنوزّعها بالتساوي على الفترة.
List<int> zekrSlotMinutes(ZekrReminderSettings settings) {
  final stored = ZekrReminderSettings.normalizeTimes(settings.times);
  if (stored.isNotEmpty) return stored;
  return ZekrReminderSettings.evenlySpacedTimes(
    count: settings.timesPerDay,
    startMinutes: settings.startMinutes,
    endMinutes: settings.endMinutes,
  );
}

/// المواعيد بعد ما تتوزع من جديد على الفترة. بيتستخدم لما المستخدم يغيّر
/// الفترة نفسها، عشان كل المواعيد تفضل جواها.
List<int> zekrSpreadTimes(ZekrReminderSettings settings) {
  return ZekrReminderSettings.evenlySpacedTimes(
    count: settings.timesPerDay,
    startMinutes: settings.startMinutes,
    endMinutes: settings.endMinutes,
  );
}

/// المواعيد بعد تغيير وقت تذكير واحد بس. الباقي بيفضل زي ما هو.
///
/// لو الوقت الجديد زي وقت تذكير تاني، التذكيرين بيتحولوا لتذكير واحد عشان
/// مايبقاش فيه إشعارين في نفس اللحظة.
List<int> zekrTimesWithSlot(
  ZekrReminderSettings settings,
  int index,
  int minuteOfDay,
) {
  final times = List<int>.from(zekrSlotMinutes(settings));
  if (index < 0 || index >= times.length) return times;
  times[index] = minuteOfDay;
  return ZekrReminderSettings.normalizeTimes(times);
}

/// المواعيد بعد إضافة تذكير جديد.
///
/// المواعيد اللي المستخدم ظبطها بتفضل زي ما هي، والجديد بيقع في أكبر فجوة
/// بينهم (أو جنب بداية الفترة أو نهايتها).
List<int> zekrTimesWithExtraSlot(ZekrReminderSettings settings) {
  final times = List<int>.from(zekrSlotMinutes(settings));
  if (times.length >= ZekrReminderSettings.maxTimesPerDay) return times;

  final start = settings.startMinutes.clamp(0, ZekrReminderSettings.lastMinuteOfDay);
  final end = settings.endMinutes.clamp(start, ZekrReminderSettings.lastMinuteOfDay);

  final points = <int>{start, ...times, end}.toList()..sort();
  var bestGap = -1;
  var insertAt = start;
  for (var i = 0; i + 1 < points.length; i++) {
    final gap = points[i + 1] - points[i];
    if (gap > bestGap) {
      bestGap = gap;
      insertAt = points[i] + gap ~/ 2;
    }
  }

  final withExtra = ZekrReminderSettings.normalizeTimes(<int>[...times, insertAt]);
  if (withExtra.length > times.length) return withExtra;

  // اليوم كله مليان (أو مفيش فجوة): بناخد أول دقيقة فاضية.
  for (var minute = 0; minute <= ZekrReminderSettings.lastMinuteOfDay; minute++) {
    if (!times.contains(minute)) {
      return ZekrReminderSettings.normalizeTimes(<int>[...times, minute]);
    }
  }
  return times;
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
