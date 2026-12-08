/// إعدادات تذكير الذكر: الصلاة على النبي والتسبيحات.
///
/// الملف ده Dart خالص من غير Flutter ولا Hive عشان الاختبارات تشتغل عليه
/// من غير تشغيل التطبيق.
library;

/// الذكر اللي التذكير بيقوله.
enum ZekrItem {
  salawat(
    id: 'salawat',
    label: 'الصلاة على النبي',
    body: 'اللهم صلِّ وسلِّم على نبينا محمد ﷺ',
    widgetText: 'اللهم صلِّ على محمد ﷺ',
  ),
  subhanAllah(
    id: 'subhan_allah',
    label: 'سبحان الله العظيم',
    body: 'سبحان الله وبحمده، سبحان الله العظيم',
    widgetText: 'سبحان الله وبحمده',
  ),
  alhamdulillah(
    id: 'alhamdulillah',
    label: 'الحمد لله',
    body: 'الحمد لله رب العالمين',
    widgetText: 'الحمد لله رب العالمين',
  ),
  laIlahaIllaAllah(
    id: 'la_ilaha_illa_allah',
    label: 'لا إله إلا الله',
    body: 'لا إله إلا الله وحده لا شريك له',
    widgetText: 'لا إله إلا الله',
  ),
  allahuAkbar(
    id: 'allahu_akbar',
    label: 'الله أكبر',
    body: 'الله أكبر كبيرًا، والحمد لله كثيرًا',
    widgetText: 'الله أكبر',
  );

  const ZekrItem({
    required this.id,
    required this.label,
    required this.body,
    required this.widgetText,
  });

  /// معرّف ثابت بيتخزن في Hive وبيتبني عليه اسم ملف الصوت.
  final String id;

  /// الاسم اللي بيظهر في الشاشة وفي عنوان الإشعار.
  final String label;

  /// نص الإشعار.
  final String body;

  /// النص اللي الويدجت بتعرضه.
  final String widgetText;

  static ZekrItem? byId(String? id) {
    for (final item in ZekrItem.values) {
      if (item.id == id) return item;
    }
    return null;
  }
}

/// القارئ اللي بيقرأ الذكر.
///
/// قارئ واحد دلوقتي: ناصر القطامي. القايمة لسه enum عشان الإعداد المحفوظ
/// القديم يرجع للافتراضي بدل ما يقع، وعشان نزوّد قرّاء تانيين من غير ما
/// نغيّر شكل التخزين.
enum ZekrReciter {
  qatami(id: 'qatami', label: 'ناصر القطامي');

  const ZekrReciter({required this.id, required this.label});

  final String id;
  final String label;

  static ZekrReciter? byId(String? id) {
    for (final reciter in ZekrReciter.values) {
      if (reciter.id == id) return reciter;
    }
    return null;
  }
}

/// إعدادات التذكير كاملة، بتتقري وتتكتب من صندوق الإعدادات.
class ZekrReminderSettings {
  const ZekrReminderSettings({
    required this.enabled,
    required this.timesPerDay,
    required this.startMinutes,
    required this.endMinutes,
    required this.reciter,
    required this.items,
  });

  /// الافتراضي: مقفول لحد ما المستخدم يفعّله، ٥ مرات في اليوم من ٨ الصبح
  /// لـ ١٠ بالليل، وكل الأذكار شغالة.
  const ZekrReminderSettings.defaults()
      : enabled = false,
        timesPerDay = defaultTimesPerDay,
        startMinutes = defaultStartMinutes,
        endMinutes = defaultEndMinutes,
        reciter = ZekrReciter.qatami,
        items = defaultItems;

  static const int defaultTimesPerDay = 5;
  static const int minTimesPerDay = 1;
  static const int maxTimesPerDay = 20;
  static const int defaultStartMinutes = 8 * 60;
  static const int defaultEndMinutes = 22 * 60;
  static const List<ZekrItem> defaultItems = <ZekrItem>[
    ZekrItem.salawat,
    ZekrItem.subhanAllah,
    ZekrItem.alhamdulillah,
    ZekrItem.laIlahaIllaAllah,
    ZekrItem.allahuAkbar,
  ];

  final bool enabled;
  final int timesPerDay;

  /// بداية ونهاية الفترة اللي التذكير بيشتغل فيها، بالدقايق من نص الليل.
  final int startMinutes;
  final int endMinutes;
  final ZekrReciter reciter;
  final List<ZekrItem> items;

  ZekrReminderSettings copyWith({
    bool? enabled,
    int? timesPerDay,
    int? startMinutes,
    int? endMinutes,
    ZekrReciter? reciter,
    List<ZekrItem>? items,
  }) {
    return ZekrReminderSettings(
      enabled: enabled ?? this.enabled,
      timesPerDay: timesPerDay ?? this.timesPerDay,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      reciter: reciter ?? this.reciter,
      items: items ?? this.items,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        keyEnabled: enabled,
        keyTimesPerDay: timesPerDay,
        keyStartMinutes: startMinutes,
        keyEndMinutes: endMinutes,
        keyReciter: reciter.id,
        keyItems: items.map((item) => item.id).toList(),
      };

  /// بيقرا الإعدادات من أي مصدر بيدّي قيمة لمفتاح، ويرجع الافتراضي لأي حاجة
  /// ناقصة أو مش معروفة.
  factory ZekrReminderSettings.fromLookup(Object? Function(String key) get) {
    const fallback = ZekrReminderSettings.defaults();
    final rawItems = get(keyItems);
    final items = <ZekrItem>[];
    if (rawItems is Iterable) {
      for (final raw in rawItems) {
        final item = ZekrItem.byId(raw is String ? raw : raw?.toString());
        if (item != null && !items.contains(item)) items.add(item);
      }
    }
    return ZekrReminderSettings(
      enabled: get(keyEnabled) is bool ? get(keyEnabled) as bool : fallback.enabled,
      timesPerDay: _asInt(get(keyTimesPerDay), fallback.timesPerDay)
          .clamp(minTimesPerDay, maxTimesPerDay),
      startMinutes: _asInt(get(keyStartMinutes), fallback.startMinutes)
          .clamp(0, 24 * 60 - 1),
      endMinutes: _asInt(get(keyEndMinutes), fallback.endMinutes)
          .clamp(0, 24 * 60 - 1),
      reciter: ZekrReciter.byId(get(keyReciter)?.toString()) ?? fallback.reciter,
      items: items.isEmpty ? fallback.items : items,
    );
  }

  static int _asInt(Object? value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static const String keyEnabled = 'zekrReminderEnabled';
  static const String keyTimesPerDay = 'zekrReminderTimesPerDay';
  static const String keyStartMinutes = 'zekrReminderStartMinutes';
  static const String keyEndMinutes = 'zekrReminderEndMinutes';
  static const String keyReciter = 'zekrReminderReciter';
  static const String keyItems = 'zekrReminderItems';
}
