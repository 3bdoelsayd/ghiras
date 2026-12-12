/// نموذج إحصائيات القرآن والتسميع
class QuranStatistics {
  // إحصائيات الختمات
  final int completedKhatmahs;
  final int currentKhatmahProgress; // 0-100%

  // إحصائيات القراءة
  final int totalPagesRead;
  final int totalAyahsRead;
  final double totalReadingHours;
  final Map<int, int> surahReadCount; // رقم السورة: عدد مرات القراءة

  // إحصائيات التسميع
  final int totalPagesTasmee;
  final int totalMistakes;
  final double tasmeeAccuracy; // 0-100%
  final Map<int, int> mistakesBySurah; // رقم السورة: عدد الأخطاء
  final List<MistakeDetail> recentMistakes;

  // إحصائيات الاستماع
  final double totalListeningHours;
  final Map<String, double> listeningByReciter; // القارئ: ساعات الاستماع

  // الإنجازات
  final List<Achievement> achievements;

  // الأنشطة اليومية (آخر 30 يوم)
  final Map<DateTime, DailyActivity> dailyActivities;

  // الأفضل
  final int longestStreak; // أطول سلسلة متواصلة (أيام)
  final int currentStreak; // السلسلة الحالية
  final DateTime? lastActivityDate;

  QuranStatistics({
    this.completedKhatmahs = 0,
    this.currentKhatmahProgress = 0,
    this.totalPagesRead = 0,
    this.totalAyahsRead = 0,
    this.totalReadingHours = 0.0,
    this.surahReadCount = const {},
    this.totalPagesTasmee = 0,
    this.totalMistakes = 0,
    this.tasmeeAccuracy = 0.0,
    this.mistakesBySurah = const {},
    this.recentMistakes = const [],
    this.totalListeningHours = 0.0,
    this.listeningByReciter = const {},
    this.achievements = const [],
    this.dailyActivities = const {},
    this.longestStreak = 0,
    this.currentStreak = 0,
    this.lastActivityDate,
  });

  /// حساب الإحصائيات من البيانات الخام
  factory QuranStatistics.fromRawData({
    required List<ReadingSession> readingSessions,
    required List<TasmeeSession> tasmeeSessions,
    required List<ListeningSession> listeningSessions,
  }) {
    // حساب إحصائيات القراءة
    int totalPages = 0;
    int totalAyahs = 0;
    double totalReadingHours = 0.0;
    Map<int, int> surahCounts = {};

    for (var session in readingSessions) {
      totalPages += session.pagesRead;
      totalAyahs += session.ayahsRead;
      totalReadingHours += session.durationMinutes / 60.0;

      for (var surah in session.surahsRead) {
        surahCounts[surah] = (surahCounts[surah] ?? 0) + 1;
      }
    }

    // حساب إحصائيات التسميع
    int totalPagesTasmee = 0;
    int totalMistakes = 0;
    Map<int, int> mistakesBySurah = {};
    List<MistakeDetail> recentMistakes = [];

    for (var session in tasmeeSessions) {
      totalPagesTasmee++;
      totalMistakes += session.mistakes.length;

      mistakesBySurah[session.surah] =
          (mistakesBySurah[session.surah] ?? 0) + session.mistakes.length;

      recentMistakes.addAll(session.mistakes);
    }

    // ترتيب الأخطاء حسب التاريخ
    recentMistakes.sort((a, b) => b.date.compareTo(a.date));
    if (recentMistakes.length > 50) {
      recentMistakes = recentMistakes.sublist(0, 50);
    }

    // حساب دقة التسميع
    double accuracy = totalPagesTasmee > 0
        ? ((totalPagesTasmee - totalMistakes / 10.0) / totalPagesTasmee * 100)
            .clamp(0, 100)
        : 0.0;

    // حساب إحصائيات الاستماع
    double totalListeningHours = 0.0;
    Map<String, double> listeningByReciter = {};

    for (var session in listeningSessions) {
      totalListeningHours += session.durationMinutes / 60.0;

      listeningByReciter[session.reciter] =
          (listeningByReciter[session.reciter] ?? 0) + session.durationMinutes / 60.0;
    }

    // حساب الأنشطة اليومية
    Map<DateTime, DailyActivity> dailyActivities = {};

    for (var session in readingSessions) {
      final date = DateTime(
        session.date.year,
        session.date.month,
        session.date.day,
      );

      if (!dailyActivities.containsKey(date)) {
        dailyActivities[date] = DailyActivity(date: date);
      }

      dailyActivities[date]!.pagesRead += session.pagesRead;
      dailyActivities[date]!.readingMinutes += session.durationMinutes;
    }

    for (var session in tasmeeSessions) {
      final date = DateTime(
        session.date.year,
        session.date.month,
        session.date.day,
      );

      if (!dailyActivities.containsKey(date)) {
        dailyActivities[date] = DailyActivity(date: date);
      }

      dailyActivities[date]!.pagesTasmee++;
      dailyActivities[date]!.mistakes += session.mistakes.length;
    }

    // حساب السلاسل (Streaks)
    final streaks = _calculateStreaks(dailyActivities);

    // حساب الإنجازات
    final achievements = _calculateAchievements(
      totalPages: totalPages,
      totalPagesTasmee: totalPagesTasmee,
      accuracy: accuracy,
      longestStreak: streaks.longest,
    );

    return QuranStatistics(
      totalPagesRead: totalPages,
      totalAyahsRead: totalAyahs,
      totalReadingHours: totalReadingHours,
      surahReadCount: surahCounts,
      totalPagesTasmee: totalPagesTasmee,
      totalMistakes: totalMistakes,
      tasmeeAccuracy: accuracy,
      mistakesBySurah: mistakesBySurah,
      recentMistakes: recentMistakes,
      totalListeningHours: totalListeningHours,
      listeningByReciter: listeningByReciter,
      achievements: achievements,
      dailyActivities: dailyActivities,
      longestStreak: streaks.longest,
      currentStreak: streaks.current,
      lastActivityDate: streaks.lastDate,
    );
  }

  static ({int longest, int current, DateTime? lastDate}) _calculateStreaks(
    Map<DateTime, DailyActivity> activities,
  ) {
    if (activities.isEmpty) {
      return (longest: 0, current: 0, lastDate: null);
    }

    final sortedDates = activities.keys.toList()..sort();

    int longestStreak = 1;
    int currentStreakCount = 1;

    for (int i = 1; i < sortedDates.length; i++) {
      final diff = sortedDates[i].difference(sortedDates[i - 1]).inDays;

      if (diff == 1) {
        currentStreakCount++;
        if (currentStreakCount > longestStreak) {
          longestStreak = currentStreakCount;
        }
      } else {
        currentStreakCount = 1;
      }
    }

    // حساب السلسلة الحالية
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);

    int current = 0;
    DateTime checkDate = todayOnly;

    while (activities.containsKey(checkDate)) {
      current++;
      checkDate = checkDate.subtract(const Duration(days: 1));
    }

    return (
      longest: longestStreak,
      current: current,
      lastDate: sortedDates.isNotEmpty ? sortedDates.last : null,
    );
  }

  static List<Achievement> _calculateAchievements({
    required int totalPages,
    required int totalPagesTasmee,
    required double accuracy,
    required int longestStreak,
  }) {
    final achievements = <Achievement>[];

    // إنجازات القراءة
    if (totalPages >= 10) {
      achievements.add(Achievement(
        id: 'read_10_pages',
        title: 'قارئ مبتدئ',
        description: 'قرأت 10 صفحات',
        icon: '📖',
        dateAchieved: DateTime.now(),
      ));
    }

    if (totalPages >= 100) {
      achievements.add(Achievement(
        id: 'read_100_pages',
        title: 'قارئ نشيط',
        description: 'قرأت 100 صفحة',
        icon: '📚',
        dateAchieved: DateTime.now(),
      ));
    }

    if (totalPages >= 604) {
      achievements.add(Achievement(
        id: 'read_quran',
        title: 'ختمة كاملة',
        description: 'أتممت قراءة القرآن الكريم',
        icon: '🏆',
        dateAchieved: DateTime.now(),
      ));
    }

    // إنجازات التسميع
    if (totalPagesTasmee >= 10 && accuracy >= 80) {
      achievements.add(Achievement(
        id: 'tasmee_10_pages',
        title: 'حافظ مجتهد',
        description: 'سمّعت 10 صفحات بدقة 80%+',
        icon: '🎯',
        dateAchieved: DateTime.now(),
      ));
    }

    if (totalPagesTasmee >= 50 && accuracy >= 90) {
      achievements.add(Achievement(
        id: 'tasmee_50_pages',
        title: 'حافظ متقن',
        description: 'سمّعت 50 صفحة بدقة 90%+',
        icon: '⭐',
        dateAchieved: DateTime.now(),
      ));
    }

    // إنجازات السلاسل
    if (longestStreak >= 7) {
      achievements.add(Achievement(
        id: 'streak_7',
        title: 'المثابر',
        description: 'قرأت لمدة 7 أيام متواصلة',
        icon: '🔥',
        dateAchieved: DateTime.now(),
      ));
    }

    if (longestStreak >= 30) {
      achievements.add(Achievement(
        id: 'streak_30',
        title: 'الملتزم',
        description: 'قرأت لمدة 30 يوم متواصل',
        icon: '💎',
        dateAchieved: DateTime.now(),
      ));
    }

    return achievements;
  }
}

/// جلسة قراءة
class ReadingSession {
  final DateTime date;
  final int pagesRead;
  final int ayahsRead;
  final int durationMinutes;
  final List<int> surahsRead;

  ReadingSession({
    required this.date,
    required this.pagesRead,
    required this.ayahsRead,
    required this.durationMinutes,
    required this.surahsRead,
  });
}

/// جلسة تسميع
class TasmeeSession {
  final DateTime date;
  final int page;
  final int surah;
  final List<MistakeDetail> mistakes;
  final double accuracy;

  TasmeeSession({
    required this.date,
    required this.page,
    required this.surah,
    required this.mistakes,
    required this.accuracy,
  });
}

/// جلسة استماع
class ListeningSession {
  final DateTime date;
  final String reciter;
  final int durationMinutes;
  final List<int> surahsListened;

  ListeningSession({
    required this.date,
    required this.reciter,
    required this.durationMinutes,
    required this.surahsListened,
  });
}

/// تفاصيل خطأ في التسميع
class MistakeDetail {
  final DateTime date;
  final int page;
  final int surah;
  final int ayah;
  final String wrongWord;
  final String correctWord;
  final String mistakeType; // 'حرف', 'تشكيل', 'كلمة'

  MistakeDetail({
    required this.date,
    required this.page,
    required this.surah,
    required this.ayah,
    required this.wrongWord,
    required this.correctWord,
    required this.mistakeType,
  });
}

/// نشاط يومي
class DailyActivity {
  final DateTime date;
  int pagesRead;
  int pagesTasmee;
  int readingMinutes;
  int mistakes;

  DailyActivity({
    required this.date,
    this.pagesRead = 0,
    this.pagesTasmee = 0,
    this.readingMinutes = 0,
    this.mistakes = 0,
  });

  bool get hasActivity => pagesRead > 0 || pagesTasmee > 0;
}

/// إنجاز
class Achievement {
  final String id;
  final String title;
  final String description;
  final String icon;
  final DateTime dateAchieved;

  Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.dateAchieved,
  });
}
