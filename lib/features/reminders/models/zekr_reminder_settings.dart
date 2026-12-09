/// إعدادات تذكير الذكر: الصلاة على النبي والتسبيح.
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
    label: 'سبحان الله وبحمده',
    body: 'سبحان الله وبحمده، سبحان الله العظيم',
    widgetText: 'سبحان الله وبحمده',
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
    required this.times,
    required this.startMinutes,
    required this.endMinutes,
    required this.reciter,
    required this.items,
  });

  /// الافتراضي: شغّال من أول تشغيل من غير ما المستخدم يفتح الإعدادات،
  /// ٣ مرات في اليوم من ٨ الصبح لـ ١٠ بالليل، والذكرين شغالين.
  ///
  /// ده الافتراضي بس: أي قيمة محفوظة في الصندوق بتغلب عليه، فلو المستخدم
  /// قفّله بنفسه بيفضل مقفول.
  const ZekrReminderSettings.defaults()
      : enabled = true,
        times = defaultTimes,
        startMinutes = defaultStartMinutes,
        endMinutes = defaultEndMinutes,
        reciter = ZekrReciter.qatami,
        items = defaultItems;

  static const int defaultTimesPerDay = 3;
  static const int minTimesPerDay = 1;
  static const int maxTimesPerDay = 20;
  static const int defaultStartMinutes = 8 * 60;
  static const int defaultEndMinutes = 22 * 60;

  /// آخر دقيقة في اليوم.
  static const int lastMinuteOfDay = 24 * 60 - 1;

  /// المواعيد الافتراضية: ٣ مرات متوزعة على الفترة الافتراضية.
  static const List<int> defaultTimes = <int>[8 * 60, 15 * 60, 22 * 60];

  static const List<ZekrItem> defaultItems = <ZekrItem>[
    ZekrItem.salawat,
    ZekrItem.subhanAllah,
  ];

  final bool enabled;

  /// مواعيد التذكير في اليوم بالدقايق من نص الليل، مرتبة. كل موعد هو تذكير
  /// واحد، والمستخدم يقدر يغيّر أي واحد فيهم لوحده.
  final List<int> times;

  /// الفترة اللي بيتشغّل فيها التذكير. بتتستخدم لما العدد يتغيّر أو الفترة
  /// نفسها تتغيّر، عشان المواعيد تتوزع من جديد.
  final int startMinutes;
  final int endMinutes;

  final ZekrReciter reciter;
  final List<ZekrItem> items;

  /// عدد المرات في اليوم = عدد المواعيد.
  int get timesPerDay => times.length;

  ZekrReminderSettings copyWith({
    bool? enabled,
    List<int>? times,
    int? startMinutes,
    int? endMinutes,
    ZekrReciter? reciter,
    List<ZekrItem>? items,
  }) {
    return ZekrReminderSettings(
      enabled: enabled ?? this.enabled,
      times: times ?? this.times,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      reciter: reciter ?? this.reciter,
      items: items ?? this.items,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        keyEnabled: enabled,
        keyTimes: times,
        keyTimesPerDay: timesPerDay,
        keyStartMinutes: startMinutes,
        keyEndMinutes: endMinutes,
        keyReciter: reciter.id,
        keyItems: items.map((item) => item.id).toList(),
      };

  /// بيقرا الإعدادات من أي مصدر بيدّي قيمة لمفتاح، ويرجع الافتراضي لأي حاجة
  /// ناقصة أو مش معروفة.
  ///
  /// الإعداد القديم كان بيحفظ العدد والفترة بس، فلو مفيش مواعيد محفوظة
  /// بنوزّعها من العدد والفترة زي الأول بالظبط.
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

    final start = _asInt(get(keyStartMinutes), fallback.startMinutes)
        .clamp(0, lastMinuteOfDay);
    final end = _asInt(get(keyEndMinutes), fallback.endMinutes)
        .clamp(0, lastMinuteOfDay);
    final count = _asInt(get(keyTimesPerDay), fallback.timesPerDay)
        .clamp(minTimesPerDay, maxTimesPerDay);

    final storedTimes = normalizeTimes(_asIntList(get(keyTimes)));
    final times = storedTimes.isNotEmpty
        ? storedTimes
        : evenlySpacedTimes(count: count, startMinutes: start, endMinutes: end);

    return ZekrReminderSettings(
      enabled: get(keyEnabled) is bool ? get(keyEnabled) as bool : fallback.enabled,
      times: times,
      startMinutes: start,
      endMinutes: end,
      reciter: ZekrReciter.byId(get(keyReciter)?.toString()) ?? fallback.reciter,
      items: items.isEmpty ? fallback.items : items,
    );
  }

  /// أوقات متوزعة بالتساوي: أول واحد على بداية الفترة وآخر واحد على نهايتها.
  /// لو المطلوب مرة واحدة بس، بتقع في نص الفترة.
  static List<int> evenlySpacedTimes({
    required int count,
    required int startMinutes,
    required int endMinutes,
  }) {
    final safeCount = count.clamp(minTimesPerDay, maxTimesPerDay);
    final start = startMinutes.clamp(0, lastMinuteOfDay);
    final end = endMinutes.clamp(start, lastMinuteOfDay);
    final span = end - start;

    if (safeCount == 1) {
      return <int>[start + span ~/ 2];
    }
    return <int>[
      for (var i = 0; i < safeCount; i++)
        start + (span * i) ~/ (safeCount - 1),
    ];
  }

  /// ترتيب المواعيد وإزالة المكرر وحصرها في اليوم، وبحد أقصى
  /// [maxTimesPerDay] موعد.
  static List<int> normalizeTimes(Iterable<int> raw) {
    final unique = <int>{};
    for (final value in raw) {
      unique.add(value.clamp(0, lastMinuteOfDay));
    }
    final sorted = unique.toList()..sort();
    if (sorted.length <= maxTimesPerDay) return sorted;
    return sorted.sublist(0, maxTimesPerDay);
  }

  static List<int> _asIntList(Object? value) {
    if (value is! Iterable) return const <int>[];
    final out = <int>[];
    for (final raw in value) {
      if (raw is int) {
        out.add(raw);
      } else if (raw is num) {
        out.add(raw.toInt());
      } else if (raw is String) {
        final parsed = int.tryParse(raw);
        if (parsed != null) out.add(parsed);
      }
    }
    return out;
  }

  static int _asInt(Object? value, int fallback) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
  }

  static const String keyEnabled = 'zekrReminderEnabled';
  static const String keyTimes = 'zekrReminderTimes';
  static const String keyTimesPerDay = 'zekrReminderTimesPerDay';
  static const String keyStartMinutes = 'zekrReminderStartMinutes';
  static const String keyEndMinutes = 'zekrReminderEndMinutes';
  static const String keyReciter = 'zekrReminderReciter';
  static const String keyItems = 'zekrReminderItems';
}
