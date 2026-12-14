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

  /// الختمة خلصت: المصحف ٦٠٤ صفحات، ومفيش صفحة ٦٠٥.
  bool get isComplete => readPages.length >= 604 || lastReadPage >= 604;

  double get progress {
    try {
      int total = (605 - initialPage);
      if (total <= 0) total = 604;
      return (readPages.length / total).clamp(0.0, 1.0);
    } catch (_) {
      return 0.0;
    }
  }
  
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

  int get targetPageForToday {
    try {
      int totalPages = 605 - initialPage;
      int days = durationDays > 0 ? durationDays : 30;
      
      // البحث عن أول يوم (d) تكون نهايته بعد آخر صفحة تمت قراءتها
      for (int d = 1; d <= days; d++) {
        int target = (initialPage + (d * totalPages / days).ceil() - 1).clamp(1, 604);
        if (target > lastReadPage) {
          return target;
        }
      }
      return 604;
    } catch (_) {
      return (lastReadPage + 20).clamp(1, 604);
    }
  }

  bool isEndOfPortion(int page) {
    try {
      int totalPages = 605 - initialPage;
      int days = durationDays > 0 ? durationDays : 30;

      // تحقق مما إذا كانت هذه الصفحة تمثل نهاية ورد لأي يوم من الأيام
      for (int d = 1; d <= days; d++) {
        int target = (initialPage + (d * totalPages / days).ceil() - 1).clamp(1, 604);
        if (page == target) return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }

  int get remainingDays {
    try {
      int ppd = pagesPerDay;
      int pagesLeft = 604 - lastReadPage;
      if (pagesLeft <= 0) return 0;
      return (pagesLeft / (ppd > 0 ? ppd : 1)).ceil();
    } catch (_) {
      return 30;
    }
  }

  int get daysSinceStart => DateTime.now().difference(startDate).inDays + 1;

  /// الصفحات اللي كان المفروض تخلص لحد آخر يوم كامل. يوم النهاردة ما بيتحسبش
  /// فايت: ختمة جديدة اتعملت النهاردة مش «متأخرة».
  int get expectedPagesRead =>
      ((daysSinceStart - 1) * pagesPerDay).clamp(0, 604);
  int get pagesBehind => (expectedPagesRead - readPages.length).clamp(0, 604);
  int get daysBehind => (pagesBehind / (pagesPerDay > 0 ? pagesPerDay : 1)).ceil();
  bool get isLagging => pagesBehind > 0;
}
