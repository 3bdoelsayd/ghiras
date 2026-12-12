import 'package:geolocator/geolocator.dart';

/// خدمة الدعاء الذكي - توصية بالأدعية حسب السياق
class SmartDuaService {
  /// الحصول على الدعاء المناسب حسب الوقت والسياق
  static Future<DuaRecommendation> getSmartDua({
    Position? location,
    String? userContext, // 'traveling', 'sick', 'exam', etc.
  }) async {
    final now = DateTime.now();
    final hour = now.hour;

    // أولوية للسياق المحدد من المستخدم
    if (userContext != null) {
      return _getDuaByContext(userContext);
    }

    // ثم حسب الموقع (إذا كان متاح)
    if (location != null) {
      final locationDua = await _getDuaByLocation(location);
      if (locationDua != null) return locationDua;
    }

    // وأخيراً حسب الوقت
    return _getDuaByTime(hour);
  }

  /// أدعية حسب السياق
  static DuaRecommendation _getDuaByContext(String context) {
    switch (context) {
      case 'traveling':
        return DuaRecommendation(
          title: 'دعاء السفر',
          arabicText: 'سُبْحَانَ الَّذِي سَخَّرَ لَنَا هَذَا وَمَا كُنَّا لَهُ مُقْرِنِينَ وَإِنَّا إِلَى رَبِّنَا لَمُنْقَلِبُونَ',
          translation: 'سبحان الذي سخر لنا هذا وما كنا له مقرنين وإنا إلى ربنا لمنقلبون',
          context: 'عند بدء السفر',
          category: DuaCategory.travel,
          source: 'سورة الزخرف',
          icon: '✈️',
        );

      case 'sick':
        return DuaRecommendation(
          title: 'دعاء المريض',
          arabicText: 'اللَّهُمَّ رَبَّ النَّاسِ، أَذْهِبِ الْبَاسَ، اشْفِ أَنْتَ الشَّافِي، لَا شِفَاءَ إِلَّا شِفَاؤُكَ، شِفَاءً لَا يُغَادِرُ سَقَمًا',
          translation: 'اللهم رب الناس، أذهب الباس، اشف أنت الشافي',
          context: 'عند المرض',
          category: DuaCategory.health,
          source: 'صحيح البخاري',
          icon: '🤲',
        );

      case 'exam':
      case 'study':
        return DuaRecommendation(
          title: 'دعاء طلب العلم',
          arabicText: 'اللَّهُمَّ انْفَعْنِي بِمَا عَلَّمْتَنِي، وَعَلِّمْنِي مَا يَنْفَعُنِي، وَزِدْنِي عِلْمًا',
          translation: 'اللهم انفعني بما علمتني، وعلمني ما ينفعني، وزدني علماً',
          context: 'عند الدراسة أو الامتحان',
          category: DuaCategory.knowledge,
          source: 'سنن الترمذي',
          icon: '📚',
        );

      case 'rain':
        return DuaRecommendation(
          title: 'دعاء نزول المطر',
          arabicText: 'اللَّهُمَّ صَيِّبًا نَافِعًا',
          translation: 'اللهم صيباً نافعاً',
          context: 'عند نزول المطر',
          category: DuaCategory.weather,
          source: 'صحيح البخاري',
          icon: '🌧️',
        );

      case 'anxiety':
      case 'worry':
        return DuaRecommendation(
          title: 'دعاء الهم والحزن',
          arabicText: 'اللَّهُمَّ إِنِّي عَبْدُكَ، ابْنُ عَبْدِكَ، ابْنُ أَمَتِكَ، نَاصِيَتِي بِيَدِكَ، مَاضٍ فِيَّ حُكْمُكَ، عَدْلٌ فِيَّ قَضَاؤُكَ، أَسْأَلُكَ بِكُلِّ اسْمٍ هُوَ لَكَ سَمَّيْتَ بِهِ نَفْسَكَ، أَوْ أَنْزَلْتَهُ فِي كِتَابِكَ، أَوْ عَلَّمْتَهُ أَحَدًا مِنْ خَلْقِكَ، أَوِ اسْتَأْثَرْتَ بِهِ فِي عِلْمِ الْغَيْبِ عِنْدَكَ، أَنْ تَجْعَلَ الْقُرْآنَ رَبِيعَ قَلْبِي، وَنُورَ صَدْرِي، وَجَلَاءَ حُزْنِي، وَذَهَابَ هَمِّي',
          translation: 'دعاء الكرب',
          context: 'عند الهم والحزن',
          category: DuaCategory.distress,
          source: 'مسند أحمد',
          icon: '💚',
        );

      case 'morning':
        return _getMorningDua();

      case 'evening':
        return _getEveningDua();

      default:
        return _getDuaByTime(DateTime.now().hour);
    }
  }

  /// أدعية حسب الموقع
  static Future<DuaRecommendation?> _getDuaByLocation(Position location) async {
    // هنا يمكن إضافة منطق للتعرف على المكان
    // مثل: هل هو في مسجد؟ في البيت؟ في المطار؟

    // مثال بسيط: إذا كان يتحرك بسرعة (في سيارة/طائرة)
    if (location.speed > 10) { // أكثر من 10 متر/ثانية
      return _getDuaByContext('traveling');
    }

    return null;
  }

  /// أدعية حسب الوقت
  static DuaRecommendation _getDuaByTime(int hour) {
    // الفجر (3-6 صباحاً)
    if (hour >= 3 && hour < 6) {
      return DuaRecommendation(
        title: 'دعاء وقت السحر',
        arabicText: 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ',
        translation: 'ربنا آتنا في الدنيا حسنة وفي الآخرة حسنة وقنا عذاب النار',
        context: 'وقت السحر - وقت الإجابة',
        category: DuaCategory.time,
        source: 'سورة البقرة',
        icon: '🌅',
      );
    }

    // الصباح (6-12 ظهراً)
    if (hour >= 6 && hour < 12) {
      return _getMorningDua();
    }

    // الظهيرة (12-15)
    if (hour >= 12 && hour < 15) {
      return DuaRecommendation(
        title: 'دعاء النهار',
        arabicText: 'اللَّهُمَّ إِنِّي أَسْأَلُكَ عِلْمًا نَافِعًا، وَرِزْقًا طَيِّبًا، وَعَمَلًا مُتَقَبَّلًا',
        translation: 'اللهم إني أسألك علماً نافعاً، ورزقاً طيباً، وعملاً متقبلاً',
        context: 'دعاء النهار',
        category: DuaCategory.time,
        source: 'سنن ابن ماجه',
        icon: '☀️',
      );
    }

    // العصر (15-18)
    if (hour >= 15 && hour < 18) {
      return DuaRecommendation(
        title: 'دعاء العصر',
        arabicText: 'اللَّهُمَّ اجْعَلْ خَيْرَ عُمْرِي آخِرَهُ، وَخَيْرَ عَمَلِي خَوَاتِمَهُ، وَخَيْرَ أَيَّامِي يَوْمَ أَلْقَاكَ',
        translation: 'اللهم اجعل خير عمري آخره، وخير عملي خواتمه',
        context: 'وقت العصر',
        category: DuaCategory.time,
        source: 'دعاء مأثور',
        icon: '🌤️',
      );
    }

    // المغرب والمساء (18-21)
    if (hour >= 18 && hour < 21) {
      return _getEveningDua();
    }

    // الليل (21-3)
    return DuaRecommendation(
      title: 'دعاء النوم',
      arabicText: 'اللَّهُمَّ بِاسْمِكَ أَمُوتُ وَأَحْيَا',
      translation: 'اللهم باسمك أموت وأحيا',
      context: 'عند النوم',
      category: DuaCategory.sleep,
      source: 'صحيح البخاري',
      icon: '🌙',
    );
  }

  static DuaRecommendation _getMorningDua() {
    return DuaRecommendation(
      title: 'أذكار الصباح',
      arabicText: 'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
      translation: 'أصبحنا وأصبح الملك لله، والحمد لله',
      context: 'عند الصباح',
      category: DuaCategory.morning,
      source: 'سنن أبي داود',
      icon: '🌄',
    );
  }

  static DuaRecommendation _getEveningDua() {
    return DuaRecommendation(
      title: 'أذكار المساء',
      arabicText: 'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
      translation: 'أمسينا وأمسى الملك لله، والحمد لله',
      context: 'عند المساء',
      category: DuaCategory.evening,
      source: 'سنن أبي داود',
      icon: '🌆',
    );
  }

  /// الحصول على أدعية مناسبة للحالة الحالية
  static List<DuaRecommendation> getAllRecommendations() {
    final hour = DateTime.now().hour;
    final recommendations = <DuaRecommendation>[];

    // إضافة الدعاء الحالي حسب الوقت
    recommendations.add(_getDuaByTime(hour));

    // إضافة أدعية عامة مهمة
    recommendations.addAll([
      _getDuaByContext('anxiety'),
      DuaRecommendation(
        title: 'الاستغفار',
        arabicText: 'أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ الَّذِي لَا إِلَهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ وَأَتُوبُ إِلَيْهِ',
        translation: 'أستغفر الله العظيم الذي لا إله إلا هو الحي القيوم وأتوب إليه',
        context: 'الاستغفار',
        category: DuaCategory.general,
        source: 'دعاء مأثور',
        icon: '🤲',
      ),
      DuaRecommendation(
        title: 'الصلاة على النبي',
        arabicText: 'اللَّهُمَّ صَلِّ عَلَى مُحَمَّدٍ وَعَلَى آلِ مُحَمَّدٍ، كَمَا صَلَّيْتَ عَلَى إِبْرَاهِيمَ وَعَلَى آلِ إِبْرَاهِيمَ، إِنَّكَ حَمِيدٌ مَجِيدٌ',
        translation: 'اللهم صل على محمد وعلى آل محمد',
        context: 'الصلاة على النبي',
        category: DuaCategory.general,
        source: 'صحيح البخاري',
        icon: '☪️',
      ),
    ]);

    return recommendations;
  }
}

/// فئات الدعاء
enum DuaCategory {
  morning,
  evening,
  sleep,
  travel,
  health,
  knowledge,
  weather,
  distress,
  time,
  general,
}

/// توصية دعاء
class DuaRecommendation {
  final String title;
  final String arabicText;
  final String translation;
  final String context;
  final DuaCategory category;
  final String source;
  final String icon;

  DuaRecommendation({
    required this.title,
    required this.arabicText,
    required this.translation,
    required this.context,
    required this.category,
    required this.source,
    required this.icon,
  });
}
