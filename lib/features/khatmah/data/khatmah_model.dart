import 'dart:convert';

class KhatmahModel {
  final String id;
  final String title;
  final DateTime startDate;
  final int durationDays;
  final int initialPage;
  int lastReadPage;

  /// تاريخ آخر مرة اتسجل فيها ورد (yyyy-MM-dd). بيستخدم عشان الزرار يسجّل
  /// ورد واحد في اليوم، مش يعدّي لورد اليوم اللي بعده كل ما يتدوس.
  String? lastPortionDate;

  /// حدود ورد النهاردة وقت ما اتسجل: بيتجمّدوا عشان الورد يفضل «٢٢ → ٤١»
  /// طول اليوم مهما قرا زيادة بعد كده. القراءة الزيادة بتتسجل كصفحات عادية.
  int? todayWardStart;
  int? todayWardEnd;

  /// آخر صفحة وقف عليها القارئ (موقع بس، مش محسوبة مقروءة). بتستخدم عشان
  /// المصحف يفتح على نفس المكان اللي سابه.
  int? lastSeenPage;

  /// وحدة الورد: 'page' صفحات، 'juz' جزء، 'hizb' حزب. الختمات القديمة
  /// اللي ما فيهاش الحقل بتتعامل صفحات عشان ما تتغيّرش.
  final String wardUnit;
  final List<int> readPages;

  KhatmahModel({
    required this.id,
    required this.title,
    required this.startDate,
    this.durationDays = 30,
    this.initialPage = 1,
    this.lastReadPage = 0,
    this.lastPortionDate,
    this.todayWardStart,
    this.todayWardEnd,
    this.lastSeenPage,
    this.wardUnit = 'page',
    this.readPages = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'startDate': startDate.toIso8601String(),
      'durationDays': durationDays,
      'initialPage': initialPage,
      'lastReadPage': lastReadPage,
      'lastPortionDate': lastPortionDate,
      'todayWardStart': todayWardStart,
      'todayWardEnd': todayWardEnd,
      'lastSeenPage': lastSeenPage,
      'wardUnit': wardUnit,
      'readPages': readPages,
    };
  }

  factory KhatmahModel.fromMap(Map<String, dynamic> map) {
    // وظيفة مساعدة لتحويل أي قيمة لرقم صحيح بأمان
    int asInt(dynamic value, int defaultValue) {
      if (value == null) return defaultValue;
      if (value is int) return value;
      return int.tryParse(value.toString()) ?? defaultValue;
    }

    return KhatmahModel(
      id: (map['id'] ?? '').toString(),
      title: (map['title'] ?? 'ختمة جديدة').toString(),
      startDate: map['startDate'] != null 
          ? DateTime.tryParse(map['startDate'].toString()) ?? DateTime.now()
          : DateTime.now(),
      durationDays: asInt(map['durationDays'], 30),
      initialPage: asInt(map['initialPage'], 1),
      lastReadPage: asInt(map['lastReadPage'], 0),
      lastPortionDate:
          (map['lastPortionDate'] == null || map['lastPortionDate'].toString().isEmpty)
              ? null
              : map['lastPortionDate'].toString(),
      todayWardStart: (map['todayWardStart'] is num)
          ? (map['todayWardStart'] as num).toInt()
          : null,
      wardUnit: (map['wardUnit'] ?? 'page').toString(),
      lastSeenPage: (map['lastSeenPage'] is num)
          ? (map['lastSeenPage'] as num).toInt()
          : null,
      todayWardEnd: (map['todayWardEnd'] is num)
          ? (map['todayWardEnd'] as num).toInt()
          : null,
      readPages: map['readPages'] != null ? List<int>.from(map['readPages']) : [],
    );
  }

  String toJson() => json.encode(toMap());

  factory KhatmahModel.fromJson(String source) => KhatmahModel.fromMap(json.decode(source));

  /// مفتاح اليوم اللي بيتخزن مع الورد: yyyy-MM-dd بالتوقيت المحلي.
  static String todayKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }

  /// ورد النهاردة اتسجل خلاص؟
  bool get wardRecordedToday => lastPortionDate == todayKey();

  /// بداية ونهاية ورد النهاردة للعرض: لو الورد اتسجل النهاردة بنعرض الحدود
  /// المتجمّدة، ولو لسه بنعرض الورد الجاي من آخر صفحة وقف عندها.
  int wardStartShown(int fallbackStart) =>
      wardRecordedToday ? (todayWardStart ?? fallbackStart) : fallbackStart;

  int wardEndShown(int fallbackEnd) =>
      wardRecordedToday ? (todayWardEnd ?? fallbackEnd) : fallbackEnd;

  /// حدود ورد النهاردة: [البداية, النهاية] بغض النظر عن تسجيله.
  (int, int) get todayWardBounds {
    final int start = wardRecordedToday
        ? (todayWardStart ?? initialPage)
        : (lastReadPage > 0 ? lastReadPage + 1 : initialPage);
    final int end = wardRecordedToday
        ? (todayWardEnd ?? targetPageForToday)
        : targetPageForToday;
    final int lo = (start <= end ? start : end).clamp(1, 604);
    final int hi = (start <= end ? end : start).clamp(1, 604);
    return (lo, hi);
  }

  /// الصفحة اللي المصحف يفتح عليها: آخر صفحة وقف عليها جوه ورد النهاردة.
  /// مفيش تقديم تلقائي لصفحة بعدها.
  int get resumePage {
    final (lo, hi) = todayWardBounds;
    final int seen = lastSeenPage ?? 0;
    final int page = seen > 0 ? seen : lo;
    return page.clamp(lo, hi).clamp(1, 604);
  }

  /// الختمة خلصت: سجّل كل صفحاتها، أو وصل لآخر المصحف ومسجل ٩٠٪ منها على
  /// الأقل (حالة البيانات القديمة اللي وصلت ٦٠٤ وبعض الصفحات مش مسجلة).
  bool get isComplete =>
      pagesRecorded >= _totalPages ||
      (lastReadPage >= 604 &&
          pagesRecorded >= (_totalPages * completionCoverage).floor());

  double get progress {
    try {
      int total = (605 - initialPage);
      if (total <= 0) total = 604;
      return (readPages.length / total).clamp(0.0, 1.0);
    } catch (_) {
      return 0.0;
    }
  }
  
  /// عدد الصفحات في ورد اليوم الواحد لو وحدة الورد صفحات.
  int get pagesPerDay {
    try {
      int days = durationDays > 0 ? durationDays : 30;
      int totalPages = 605 - initialPage;
      if (totalPages <= 0) totalPages = 604;
      int ppd = (totalPages / days).ceil();
      return ppd > 0 ? ppd : 1;
    } catch (_) {
      return 20;
    }
  }

  static const List<int> juzStartPages = [1, 22, 42, 62, 82, 102, 121, 142, 162, 182, 201, 221, 242, 262, 282, 302, 322, 342, 362, 382, 402, 422, 442, 462, 482, 502, 522, 542, 562, 582, 605];

  /// عدد صفحات الختمة (الختمة اللي بتبدأ من جزء ٤ عندها ٥٤٣).
  int get totalPages {
    final int total = 605 - initialPage;
    return total <= 0 ? 604 : total;
  }

  int get _totalPages => totalPages;

  /// أقل تغطية مقبولة عشان الوقوف على آخر المصحف يتحسب ختمة: ٩٠٪ من
  /// الصفحات مسجلة. من غير الشرط ده، صفحة واحدة على ٦٠٤ كانت بتتحسب ختمة
  /// كاملة وتضخّم عدّاد «ختمات مكتملة».
  static const double completionCoverage = 0.9;

  int get _days => durationDays > 0 ? durationDays : 30;

  /// حدود كل الأوراد بالترتيب حسب وحدة الورد:
  /// جزء = ٣٠ ورد على حدود الأجزاء، حزب = ٦٠ ورد (نص كل جزء)،
  /// صفحات = ورد كل يوم بحجم ثابت على مدى أيام الختمة.
  List<(int, int)> get wardRanges {
    final List<(int, int)> ranges = [];
    if (wardUnit == 'juz' || wardUnit == 'hizb') {
      for (var i = 0; i < 30; i++) {
        final int start = juzStartPages[i];
        final int end = juzStartPages[i + 1] - 1;
        if (end < initialPage) continue;
        final int s = start < initialPage ? initialPage : start;
        if (wardUnit == 'hizb') {
          final int mid = s + ((end - s + 1) / 2).ceil();
          ranges.add((s, mid - 1));
          ranges.add((mid, end));
        } else {
          ranges.add((s, end));
        }
      }
      return ranges;
    }
    int prevEnd = initialPage - 1;
    for (var d = 1; d <= _days; d++) {
      final int target =
          (initialPage + (d * _totalPages / _days).ceil() - 1).clamp(1, 604);
      if (target <= prevEnd) continue;
      ranges.add((prevEnd + 1, target));
      prevEnd = target;
    }
    if (prevEnd < 604) ranges.add((prevEnd + 1, 604));
    return ranges;
  }

  int get totalWards => wardRanges.length;

  /// كام ورد في اليوم عشان الختمة تخلص في مدتها.
  int get wardsPerDay {
    final int total = totalWards;
    if (total <= 0) return 1;
    final int per = (total / _days).ceil();
    return per > 0 ? per : 1;
  }

  /// رقم الورد اللي هو فيه دلوقتي: أول ورد آخرُه لسه ما اتسجلش.
  int get currentWardIndex {
    final ranges = wardRanges;
    if (ranges.isEmpty) return 0;
    for (var i = 0; i < ranges.length; i++) {
      if (ranges[i].$2 > lastReadPage) return i;
    }
    return ranges.length - 1;
  }

  /// الأوراد اللي خلصت.
  int get wardsDone => currentWardIndex;

  /// الأوراد اللي خلصت في الختمة كلها (الختمة المكتملة = كل أورادها).
  int get wardsCompleted => isComplete ? totalWards : currentWardIndex;

  /// الصفحات المسجلة فعلًا: أرقام صحيحة جوه ١..٦٠٤ ومن غير تكرار.
  int get pagesRecorded =>
      readPages.where((p) => p >= 1 && p <= 604).toSet().length;

  /// الأوراد اللي فاضلة بعد الورد الحالي.
  int get wardsRemaining =>
      (totalWards - currentWardIndex - 1).clamp(0, totalWards);

  (int, int) get currentWard {
    final ranges = wardRanges;
    if (ranges.isEmpty) return (initialPage.clamp(1, 604), 604);
    return ranges[currentWardIndex.clamp(0, ranges.length - 1)];
  }

  /// وصف وحدة الورد: «صفحة» / «جزء» / «حزب».
  String get wardUnitLabel =>
      wardUnit == 'juz' ? 'جزء' : (wardUnit == 'hizb' ? 'حزب' : 'صفحة');

  /// نص «الورد اليومي» في الكارت.
  String get dailyWardLabel {
    if (wardUnit == 'juz') return '$wardsPerDay جزء/يوم';
    if (wardUnit == 'hizb') return '$wardsPerDay حزب/يوم';
    return '$pagesPerDay ص/يوم';
  }

  /// آخر صفحة مسموح بيها النهاردة: نهاية الورد الحالي.
  int get targetPageForToday {
    if (wardRecordedToday && todayWardEnd != null) {
      return todayWardEnd!.clamp(1, 604);
    }
    return currentWard.$2.clamp(1, 604);
  }

  bool isEndOfPortion(int page) => wardRanges.any((r) => r.$2 == page);

  int get remainingDays {
    final int remaining = wardsRemaining + (wardRecordedToday ? 0 : 1);
    if (remaining <= 0) return 0;
    return (remaining / wardsPerDay).ceil();
  }

  int get daysSinceStart => DateTime.now().difference(startDate).inDays + 1;

  /// فرق الجدول بالأيام: موجب = سابق لختمته، سالب = متأخر.
  /// يوم النهاردة ما بيتحسبش فايت، عشان ختمة جديدة ما تطلعش متأخرة.
  int get scheduleDays {
    // المطلوب لحد آخر يوم كامل، ولو ورد النهاردة اتسجل تبقى حصة النهاردة
    // متحققة كمان — فمفيش «متأخر» لمجرد إن اليوم لسه ما خلصش.
    final int expected = (daysSinceStart - 1) * wardsPerDay +
        (wardRecordedToday ? wardsPerDay : 0);
    final int diff = wardsDone - expected;
    if (diff == 0) return 0;
    return diff > 0
        ? (diff / wardsPerDay).floor()
        : -((-diff) / wardsPerDay).ceil();
  }

  int get daysBehind => scheduleDays < 0 ? -scheduleDays : 0;
  int get daysAhead => scheduleDays > 0 ? scheduleDays : 0;
  bool get isLagging => scheduleDays < 0;
  bool get isAhead => scheduleDays > 0;
}
