/// بيانات القراء المتاحين للمقارنة والاستماع
class ReciterData {
  final String id;
  final String name;
  final String nameAr;
  final String? description;
  final String audioBaseUrl;
  final bool isLocal; // ملف محلي أم عن طريق الإنترنت

  const ReciterData({
    required this.id,
    required this.name,
    required this.nameAr,
    this.description,
    required this.audioBaseUrl,
    this.isLocal = false,
  });

  /// مسار الملف الصوتي لآية معينة
  String audioUrlForAyah(int surah, int ayah) {
    final surahStr = surah.toString().padLeft(3, '0');
    final ayahStr = ayah.toString().padLeft(3, '0');

    if (isLocal) {
      return 'assets/audio/reciters/$id/$surahStr$ayahStr.mp3';
    } else {
      return '$audioBaseUrl/$surahStr$ayahStr.mp3';
    }
  }
}

/// قائمة القراء المتاحين
final availableReciters = [
  // القراء الذين يمكن تحميلهم من الإنترنت
  const ReciterData(
    id: 'husary',
    name: 'Mahmoud Khalil Al-Hussary',
    nameAr: 'محمود خليل الحصري',
    description: 'تلاوة مجودة - Murattal',
    audioBaseUrl: 'https://everyayah.com/data/Husary_128kbps',
    isLocal: false,
  ),
  const ReciterData(
    id: 'minshawi',
    name: 'Mohamed Siddiq El-Minshawi',
    nameAr: 'محمد صديق المنشاوي',
    description: 'تلاوة مجودة - Murattal',
    audioBaseUrl: 'https://everyayah.com/data/Minshawy_Murattal_128kbps',
    isLocal: false,
  ),
  const ReciterData(
    id: 'abdulbasit',
    name: 'Abdul Basit Abdus Samad',
    nameAr: 'عبد الباسط عبد الصمد',
    description: 'تلاوة مجودة - Murattal',
    audioBaseUrl: 'https://everyayah.com/data/Abdul_Basit_Murattal_192kbps',
    isLocal: false,
  ),
  const ReciterData(
    id: 'alafasy',
    name: 'Mishary Rashid Alafasy',
    nameAr: 'مشاري راشد العفاسي',
    description: 'تلاوة واضحة',
    audioBaseUrl: 'https://everyayah.com/data/Alafasy_128kbps',
    isLocal: false,
  ),
  const ReciterData(
    id: 'sudais',
    name: 'Abdur-Rahman As-Sudais',
    nameAr: 'عبد الرحمن السديس',
    description: 'إمام الحرم المكي',
    audioBaseUrl: 'https://everyayah.com/data/Abdurrahmaan_As-Sudais_192kbps',
    isLocal: false,
  ),

  // يمكن إضافة قراء محليين لاحقاً
  // const ReciterData(
  //   id: 'custom_local',
  //   name: 'Local Reciter',
  //   nameAr: 'قارئ محلي',
  //   audioBaseUrl: '',
  //   isLocal: true,
  // ),
];

/// الحصول على قارئ من المعرف
ReciterData? getReciterById(String id) {
  try {
    return availableReciters.firstWhere((r) => r.id == id);
  } catch (_) {
    return null;
  }
}
