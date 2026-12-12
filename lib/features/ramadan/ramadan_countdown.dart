/// عداد رمضان - حساب الأيام المتبقية لرمضان
class RamadanCountdown {
  /// الحصول على معلومات رمضان القادم
  /// ملاحظة: التواريخ تقريبية - يجب التأكد من التقويم الرسمي
  static RamadanInfo getNextRamadan() {
    final today = DateTime.now();

    // تواريخ رمضان التقريبية للسنوات القادمة (ميلادي)
    // يجب تحديث هذه التواريخ كل سنة
    final ramadanDates = {
      2025: DateTime(2025, 2, 28), // 1 رمضان 1446
      2026: DateTime(2026, 2, 17), // 1 رمضان 1447
      2027: DateTime(2027, 2, 6),  // 1 رمضان 1448
      2028: DateTime(2028, 1, 26), // 1 رمضان 1449
      2029: DateTime(2029, 1, 15), // 1 رمضان 1450
      2030: DateTime(2030, 1, 5),  // 1 رمضان 1451
    };

    // البحث عن أقرب رمضان قادم
    DateTime? nextRamadan;
    for (var year = today.year; year <= 2030; year++) {
      final ramadanDate = ramadanDates[year];
      if (ramadanDate != null && ramadanDate.isAfter(today)) {
        nextRamadan = ramadanDate;
        break;
      }
    }

    // إذا لم نجد تاريخ، نستخدم تاريخ تقريبي
    if (nextRamadan == null) {
      nextRamadan = DateTime(today.year + 1, 3, 1);
    }

    // حساب الأيام المتبقية
    final daysRemaining = nextRamadan.difference(today).inDays;

    // هل نحن في رمضان؟
    bool isRamadan = false;
    int currentDay = 0;

    for (var entry in ramadanDates.entries) {
      final ramadanStart = entry.value;
      final ramadanEnd = ramadanStart.add(const Duration(days: 29));

      if (today.isAfter(ramadanStart) && today.isBefore(ramadanEnd)) {
        isRamadan = true;
        currentDay = today.difference(ramadanStart).inDays + 1;
        break;
      }
    }

    return RamadanInfo(
      isRamadan: isRamadan,
      daysRemaining: daysRemaining > 0 ? daysRemaining : 0,
      daysPassed: currentDay,
      ramadanStartDate: nextRamadan,
      hijriYear: 1446 + (today.year - 2025), // تقريبي
      currentDay: currentDay,
    );
  }

  /// الحصول على رسالة تحفيزية حسب الوقت
  static String getMotivationalMessage(RamadanInfo info) {
    if (info.isRamadan) {
      if (info.currentDay <= 10) {
        return '🌙 العشر الأوائل - أيام الرحمة';
      } else if (info.currentDay <= 20) {
        return '🌙 العشر الأواسط - أيام المغفرة';
      } else {
        return '🌙 العشر الأواخر - أيام العتق من النار';
      }
    } else {
      if (info.daysRemaining <= 7) {
        return '⏰ قريباً جداً! استعد لاستقبال رمضان';
      } else if (info.daysRemaining <= 30) {
        return '📅 رمضان على الأبواب';
      } else if (info.daysRemaining <= 60) {
        return '🕌 ابدأ التحضير لشهر رمضان';
      } else {
        return '🌙 نسأل الله أن يبلغنا رمضان';
      }
    }
  }

  /// أدعية رمضان حسب اليوم
  static String getDuaOfDay(int day) {
    final duas = {
      1: 'اللهم اجعل صيامي فيه صيام الصائمين، وقيامي فيه قيام القائمين',
      2: 'اللهم قربني فيه إلى مرضاتك، وجنبني فيه من سخطك ونقماتك',
      3: 'اللهم ارزقني فيه الذهن والتنبيه، وباعدني فيه من السفاهة والتمويه',
      10: 'اللهم اجعلني فيه من المتوكلين عليك، واجعلني فيه من الفائزين لديك',
      15: 'اللهم ارزقني فيه طاعة الخاشعين، واشرح فيه صدري بإنابة المخبتين',
      20: 'اللهم افتح لي فيه أبواب الجنان، وأغلق عني فيه أبواب النيران',
      27: 'اللهم ارزقني فيه فضل ليلة القدر، وصير أموري فيه من العسر إلى اليسر',
      29: 'اللهم غشني فيه بالرحمة، وارزقني فيه التوفيق والعصمة',
    };

    return duas[day] ?? 'اللهم بلغنا رمضان وأعنا على الصيام والقيام وغض البصر وحفظ اللسان';
  }
}

/// معلومات رمضان
class RamadanInfo {
  final bool isRamadan;
  final int daysRemaining;
  final int daysPassed;
  final DateTime ramadanStartDate;
  final int hijriYear;
  final int currentDay;

  RamadanInfo({
    required this.isRamadan,
    required this.daysRemaining,
    required this.daysPassed,
    required this.ramadanStartDate,
    required this.hijriYear,
    required this.currentDay,
  });

  /// النسبة المئوية لرمضان (إذا كنا فيه)
  double get progressPercentage {
    if (!isRamadan) return 0;
    return (currentDay / 29.0 * 100).clamp(0, 100);
  }

  /// رسالة العد التنازلي
  String get countdownMessage {
    if (isRamadan) {
      return 'اليوم $currentDay من رمضان';
    } else if (daysRemaining == 0) {
      return 'غداً إن شاء الله يبدأ رمضان! 🌙';
    } else if (daysRemaining == 1) {
      return 'باقي يوم واحد على رمضان! 🎉';
    } else {
      return 'باقي $daysRemaining يوم على رمضان';
    }
  }
}
