import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:adhan/adhan.dart';
import 'package:get/get.dart';
import 'package:quran/quran.dart' as quran;
import 'package:share_plus/share_plus.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/utils/app_router.dart';
import '../khatmah/logic/khatmah_controller.dart';
import '../main_layout.dart';
import '../../core/services/prayer_service.dart';
import '../../core/services/notification_service.dart';
import '../../shared/widgets/support_dialog.dart';
import '../../shared/widgets/dua_card.dart';
import '../../core/utils/launch_dialogs.dart';
import '../updates/whats_new.dart';
import 'package:hive/hive.dart';
import '../ramadan/ramadan_widget.dart';
import '../smart_dua/smart_dua_widget.dart';


/// ألوان الصفحة الرئيسية في الوضع الداكن.
///
/// الوضع الداكن هنا مقصود بذوق مختلف عن باقي الشاشات: خلفية رمادي غامق (مش
/// أسود) وكروت أخضر غامق هادي بنص أبيض. الوضع الفاتح بيرجّع نفس قيم
/// [AppColors] بالحرف، فالشكل الفاتح ما بيتغيرش.
class HomePalette {
  static bool get _dark => AppColors.isDark;

  /// خلفية الشاشة: رمادي غامق بدل الأسود.
  static Color get bg => _dark ? const Color(0xFF212524) : AppColors.background;

  /// خلفية الكروت: أخضر غامق هادي.
  static Color get card => _dark ? const Color(0xFF2B4438) : AppColors.surface;

  /// تدرّج الكروت الخضراء (المواقيت/الختمة).
  static Color get cardGrad1 => _dark ? const Color(0xFF2F4C40) : AppColors.prayerCardGrad1;
  static Color get cardGrad2 => _dark ? const Color(0xFF21362C) : AppColors.prayerCardGrad2;

  /// صندوق غائر جوه كارت (نص الآية/الذكر).
  static Color get sunken => _dark ? const Color(0xFF22362C) : AppColors.background;

  static Color get text => _dark ? Colors.white : AppColors.textDark;
  static Color get textMuted => _dark ? const Color(0xFFC3D2CA) : AppColors.textGrey;

  /// لون العناوين والأيقونات المميزة على الكارت الغامق.
  static Color get accent => _dark ? const Color(0xFF9FD3B6) : AppColors.primary;

  /// وهج ذهبي الزخرفة في الخلفية: أهدى بكتير على الرمادي عشان ما يطلعش
  /// بقعة بنّي.
  static Color get goldGlow => _dark
      ? const Color(0xFFC9A84C).withOpacity(0.03)
      : const Color(0xFFC9A84C).withOpacity(0.08);
  static Color get goldGlowSoft => _dark
      ? const Color(0xFFC9A84C).withOpacity(0.008)
      : const Color(0xFFC9A84C).withOpacity(0.01);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.random, this.now});

  /// وقت ثابت للاختبارات (العداد وسطر الترحيب). التطبيق بيسيبها فاضية.
  final DateTime? now;

  /// مصدر العشوائية لآية اليوم. الاختبارات بتديها seed ثابت عشان الشاشة
  /// تترسم بنفس الآية كل مرة؛ التطبيق بيسيبها فاضية فيبقى عشوائي زي ما هو.
  final Random? random;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late PrayerService _prayerService;
  Timer? _timer;
  final RxString _timeUntilNext = ''.obs;
  // final Box _settingsBox = Hive.box('settings');
  bool _showAllFeatures = false;


  late int _randomSurah;
  late int _randomVerse;

  @override
  void initState() {
    super.initState();
    if (!Get.isRegistered<PrayerService>()) {
      Get.put(PrayerService(), permanent: true);
    }
    _prayerService = Get.find<PrayerService>();

    if (!Get.isRegistered<KhatmahController>()) {
      Get.put(KhatmahController(), permanent: true);
    }

    _startTimer();
    _refreshRandomContent();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (Get.isRegistered<NotificationService>()) {
        Get.find<NotificationService>().requestFullPermissions();
      }
      // «الجديد في التحديث» بيظهر مرة واحدة بعد كل تحديث، وبياخد مكان
      // النوافذ التانية في الفتحة دي عشان ما يبقاش فيه كذا نافذة ورا بعض.
      final shownWhatsNew = await WhatsNew.showIfDue(context);
      if (shownWhatsNew || !mounted) return;
      _checkSupportDialog();
    });
  }

  void _checkSupportDialog() {
    final box = Hive.box('settings');
    int openCount = box.get('app_open_count', defaultValue: 0);
    openCount++;
    box.put('app_open_count', openCount);

    final pending = box.get('dua_card_pending', defaultValue: false) == true;
    final dialogs =
        LaunchDialogs.forOpen(openCount: openCount, pending: pending);
    box.put('dua_card_pending', dialogs.duaPending);

    if (dialogs.support) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          SupportDialog.show(context);
        }
      });
    }
    // كارت الدعاء خفيف: ما بيظهرش في وضع التسميع ولا القراءة.
    if (dialogs.dua) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted && !_inQuranReader()) {
          DuaCard.show(context);
        }
      });
    }
  }

  /// هل إحنا في القرآن/المصحف (قراءة أو تسميع)؟ الكارت ما بيظهرش هناك.
  bool _inQuranReader() {
    final path =
        GoRouter.of(context).routeInformationProvider.value.uri.path;
    return path.startsWith(AppRouter.mushaf) ||
        path.startsWith(AppRouter.quranHome);
  }

  Random get _random => widget.random ?? _fallbackRandom;
  final Random _fallbackRandom = Random();

  void _initRandomContent() {
    _randomSurah = _random.nextInt(114) + 1;
    _randomVerse = _random.nextInt(quran.getVerseCount(_randomSurah)) + 1;
  }

  void _refreshRandomContent() {
    if (mounted) {
      setState(() {
        _randomSurah = _random.nextInt(114) + 1;
        _randomVerse = _random.nextInt(quran.getVerseCount(_randomSurah)) + 1;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _timer = null;
    super.dispose();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_prayerService.prayerTimes.value != null) {
        _updateCountdown();
      }
    });
  }

  void _updateCountdown() {
    final prayerTimes = _prayerService.prayerTimes.value;
    if (prayerTimes == null) return;

    final now = widget.now ?? DateTime.now();
    final nextPrayer = prayerTimes.nextPrayer();
    DateTime nextTime;

    if (nextPrayer == Prayer.none) {
      nextTime = prayerTimes.fajr.add(const Duration(days: 1));
    } else {
      nextTime = prayerTimes.timeForPrayer(nextPrayer)!;
    }

    final diff = nextTime.difference(now);
    if (diff.isNegative) {
      _prayerService.updateSettings();
      return;
    }

    final hours = diff.inHours;
    final minutes = diff.inMinutes % 60;
    final seconds = diff.inSeconds % 60;

    _timeUntilNext.value = '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String _getPrayerName(Prayer prayer) {
    switch (prayer) {
      case Prayer.fajr: return 'الفجر';
      case Prayer.dhuhr: return 'الظهر';
      case Prayer.asr: return 'العصر';
      case Prayer.maghrib: return 'المغرب';
      case Prayer.isha: return 'العشاء';
      case Prayer.sunrise: return 'الشروق';
      default: return 'الفجر';
    }
  }

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    debugPrint("HomeScreen: build() called");
    return Scaffold(
      backgroundColor: HomePalette.bg,
      body: Stack(
        children: [
          Positioned(
            top: -150,
            right: -100,
            child: Container(
              width: 350,
              height: 350,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.primary.withOpacity(0.12),
                    AppColors.primary.withOpacity(0.02),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -100,
            left: -80,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    HomePalette.goldGlow,
                    HomePalette.goldGlowSoft,
                  ],
                ),
              ),
            ),
          ),
          ..._buildDecorativeParticles(),
          Positioned.fill(
            child: SafeArea(
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  _buildAnimatedHeader(),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 12),
                          _buildGreetingSection(),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                  _buildPrayerCardWithLocation(),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: _buildSectionTitle('ورد اليوم', ''),
                    ),
                  ),
                  _buildKhatmahCard(),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: _buildSectionTitle('محتوى يومي', ''),
                    ),
                  ),
                  _buildDailyContentCards(),
                  const SliverToBoxAdapter(child: SizedBox(height: 40)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildDecorativeParticles() {
    return [
      Positioned(top: 120, left: 30, child: _particle(6, AppColors.primary.withOpacity(0.15))),
      Positioned(top: 280, right: 40, child: _particle(4, const Color(0xFFC9A84C).withOpacity(0.2))),
      Positioned(top: 450, left: 60, child: _particle(5, AppColors.primary.withOpacity(0.1))),
      Positioned(top: 600, right: 50, child: _particle(3, const Color(0xFFC9A84C).withOpacity(0.15))),
    ];
  }

  Widget _particle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget _buildAnimatedHeader() {
    return SliverAppBar(
      floating: true,
      snap: true,
      elevation: 0,
      backgroundColor: Colors.transparent,
      expandedHeight: 70,
      flexibleSpace: FlexibleSpaceBar(
        background: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Image.asset('assets/images/logo.png', height: 32),
                  const SizedBox(width: 12),
                   Text(
                    AppStrings.appName,
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                      fontFamily: 'Cairo',
                      color: HomePalette.text,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () => context.push(AppRouter.settings),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: HomePalette.card,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(Icons.settings_outlined, color: HomePalette.text, size: 22),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGreetingSection() {
    final hour = DateTime.now().hour;
    final greeting = (hour >= 5 && hour < 12)
        ? 'صباح النور ☀️'
        : (hour >= 12 && hour < 17)
        ? 'طاب يومك 🌤️'
        : 'مساء الخير 🌙';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
         Text(
          'السلام عليكم ورحمة الله',
          style: TextStyle(
            color: HomePalette.textMuted,
            fontSize: 13,
            fontWeight: FontWeight.w500,
            fontFamily: 'Cairo',
          ),
        ),
        const SizedBox(height: 2),
        Text(
          greeting,
          style: TextStyle(
            color: HomePalette.text,
            fontSize: 22,
            fontWeight: FontWeight.w900,
            fontFamily: 'Cairo',
            height: 1.2,
          ),
        ),
      ],
    );
  }

  Widget _buildPrayerCardWithLocation() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Obx(() {
          final prayerTimes = _prayerService.prayerTimes.value;
          if (prayerTimes == null || _prayerService.isLoading.value) {
            return _buildPrayerCardSkeleton();
          }
          return _buildPrayerCardContent(prayerTimes);
        }),
      ),
    );
  }

  Widget _buildPrayerCardSkeleton() {
    return Container(
      height: 160,
      decoration: BoxDecoration(
        color: HomePalette.card,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadow,
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
    );
  }

  Widget _buildPrayerCardContent(PrayerTimes prayerTimes) {
    try {
      final nextPrayer = prayerTimes.nextPrayer();
      final prayerName = _getPrayerName(nextPrayer);
      final prayerTime = nextPrayer == Prayer.none
          ? prayerTimes.fajr
          : prayerTimes.timeForPrayer(nextPrayer) ?? prayerTimes.fajr;
      
      // أرقام لاتينية: «٥» العربية-الهندية بتتشابه مع «٠» على أحجام الخط
      // الصغيرة، ووقت الصلاة غلطه مش مقبول. كمان ده نفس شكل الويدجت.
      final String timeString = _formatTimeLatin(prayerTime);

      final prayers = [
        {'name': 'الفجر', 'time': prayerTimes.fajr},
        {'name': 'الظهر', 'time': prayerTimes.dhuhr},
        {'name': 'العصر', 'time': prayerTimes.asr},
        {'name': 'المغرب', 'time': prayerTimes.maghrib},
        {'name': 'العشاء', 'time': prayerTimes.isha},
      ];

      final activePrayerIndex = prayers.indexWhere((p) => p['name'] == prayerName);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [HomePalette.cardGrad1, HomePalette.cardGrad2],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22), // ✅ كان 28
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A5F4A).withOpacity(0.25),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22), // ✅ كان 28
        child: Stack(
          children: [
            Positioned(
              top: -40,
              right: -40,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFFC9A84C).withOpacity(0.08),
                ),
              ),
            ),
            Positioned(
              bottom: -30,
              left: -30,
              child: Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.03),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12), // ✅ كان 16
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        constraints: const BoxConstraints(maxWidth: 160),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFC9A84C).withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.location_on_rounded,
                              color: Color(0xFFC9A84C),
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _prayerService.currentCity.value,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  fontFamily: 'Cairo',
                                  overflow: TextOverflow.ellipsis,
                                ),
                                maxLines: 1,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFC9A84C).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: const Color(0xFFC9A84C).withOpacity(0.4),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.access_time_filled_rounded,
                              color: Color(0xFFC9A84C),
                              size: 11, // ✅ كان 12
                            ),
                            const SizedBox(width: 4),
                            Obx(() => Text(
                              _timeUntilNext.value,
                              style: const TextStyle(
                                color: Color(0xFFC9A84C),
                                fontSize: 10, // ✅ كان 11
                                fontWeight: FontWeight.w700,
                                fontFamily: 'Cairo',
                              ),
                            )),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10), // ✅ كان 14
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'الصلاة القادمة',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                              fontSize: 10, // ✅ كان 11
                              fontFamily: 'Cairo',
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            prayerName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18, // ✅ كان 22
                              fontWeight: FontWeight.w900,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'موعد الصلاة',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                              fontSize: 10, // ✅ كان 11
                              fontFamily: 'Cairo',
                            ),
                          ),
                          const SizedBox(height: 2),
                          // الرقم لازم يكون كبير كفاية: «٥» العربية-الهندية
                          // بتتشابه مع «٠» على الأحجام الصغيرة.
                          Text(
                            timeString,
                            style: const TextStyle(
                              color: Color(0xFFC9A84C),
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10), // ✅ كان 14
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8), // ✅ كان 10,10
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.08),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: prayers.asMap().entries.map((entry) {
                        final index = entry.key;
                        final prayer = entry.value;
                        final isActive = index == activePrayerIndex;
                        final time = _formatTimeLatin(prayer['time'] as DateTime);

                        return Column(
                          children: [
                            Container(
                              width: 5, // ✅ كان 6
                              height: 5, // ✅ كان 6
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isActive
                                    ? const Color(0xFFC9A84C)
                                    : Colors.white.withOpacity(0.2),
                                boxShadow: isActive
                                    ? [
                                  BoxShadow(
                                    color: const Color(0xFFC9A84C).withOpacity(0.5),
                                    blurRadius: 6,
                                  ),
                                ]
                                    : null,
                              ),
                            ),
                            const SizedBox(height: 4), // ✅ كان 6
                            Text(
                              prayer['name'] as String,
                              style: TextStyle(
                                color: isActive ? Colors.white : Colors.white.withOpacity(0.5),
                                fontSize: 9, // ✅ كان 10
                                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                                fontFamily: 'Cairo',
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              time,
                              style: TextStyle(
                                color: isActive ? const Color(0xFFC9A84C) : Colors.white.withOpacity(0.4),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFamily: 'Cairo',
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    } catch (e) {
      return _buildPrayerCardSkeleton();
    }
  }

  Widget _buildKhatmahCard() {
    final khatmahController = Get.find<KhatmahController>();
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Obx(() {
            // مراقبة عدد الختمات لضمان التفاعل
            final int khatmatCount = khatmahController.khatmat.length;
            
            if (khatmatCount == 0) {
              return GestureDetector(
                onTap: () => context.push(AppRouter.khatmah),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [HomePalette.cardGrad1, HomePalette.cardGrad2],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF1A5F4A).withOpacity(0.3),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.menu_book_rounded, color: Colors.white70, size: 38),
                      const SizedBox(height: 8),
                      const Text(
                        'لا توجد ختمة نشطة',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'Cairo',
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'ابدأ ختمة جديدة الآن',
                        style: TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final activeKhatmah = khatmahController.khatmat.first;

            // حماية إضافية للبيانات
            final int startPage = (activeKhatmah.lastReadPage + 1).clamp(1, 604);
            int targetPage = 604;
            try {
               targetPage = activeKhatmah.targetPageForToday;
            } catch (_) {}
            
            final String khatmahName = activeKhatmah.title;
            // final double progress = activeKhatmah.progress;

            String firstVerseOfPage = "";
            String surahName = "";
            int vNum = 0;

            try {
              final pageData = quran.getPageData(startPage);
              if (pageData.isNotEmpty) {
                final sNum = pageData.first['surah'] ?? 1;
                vNum = (pageData.first['start'] ?? 1) as int;
                surahName = quran.getSurahNameArabic(sNum);
                firstVerseOfPage = quran.getVerse(sNum, vNum);
              }
            } catch (_) {}

            return GestureDetector(
              onTap: () => context.push(AppRouter.khatmah),
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [HomePalette.cardGrad1, HomePalette.cardGrad2],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(15), 
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF1A5F4A).withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Stack(
                    children: [
                      Positioned(
                        top: -30,
                        left: -30,
                        child: Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFFC9A84C).withOpacity(0.05),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12), 
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.menu_book_rounded,
                                      color: Color(0xFFC9A84C),
                                      size: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      khatmahName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        fontFamily: 'Cairo',
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    'من ص $startPage إلى ص $targetPage', 
                                    style: const TextStyle(
                                      color: Color(0xFFC9A84C),
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'Cairo',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.05),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.white.withOpacity(0.05)),
                              ),
                              child: Column(
                                children: [
                                  // الآية برقمها بين الأقواس زي المصحف، ومن غير
                                  // أي قص: الكارت بيطول على قد الآية.
                                  Text(
                                    vNum > 0
                                        ? '﴿${_arabicDigits(vNum)}﴾ $firstVerseOfPage'
                                        : firstVerseOfPage,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontFamily: 'UthmanicHafs13',
                                      height: 1.5,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'سورة $surahName', 
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10,
                                      fontFamily: 'Cairo',
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Text(
                                  'التقدم: ${(activeKhatmah.progress * 100).toInt()}%',
                                  style: const TextStyle(color: Colors.white60, fontSize: 9, fontFamily: 'Cairo'),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(2),
                                    child: LinearProgressIndicator(
                                      value: activeKhatmah.progress,
                                      backgroundColor: Colors.white.withOpacity(0.1),
                                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFFC9A84C)),
                                      minHeight: 3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      );
  }

  /// وقت الصلاة بأرقام لاتينية مع ص/م — أوضح من الأرقام العربية-الهندية
  /// على الأحجام الصغيرة، ونفس تنسيق الويدجت بالظبط.
  static String _formatTimeLatin(DateTime time) {
    int hour = time.hour % 12;
    if (hour == 0) hour = 12;
    final String minute = time.minute.toString().padLeft(2, '0');
    final String period = time.hour >= 12 ? 'م' : 'ص';
    return '$hour:$minute $period';
  }

  /// أرقام عربية-هندية لأرقام الآيات زي ما هي في المصحف.
  static String _arabicDigits(int n) {
    const String latin = '0123456789';
    const String arabic = '٠١٢٣٤٥٦٧٨٩';
    final String s = n.toString();
    final StringBuffer out = StringBuffer();
    for (final ch in s.split('')) {
      final int i = latin.indexOf(ch);
      out.write(i == -1 ? ch : arabic[i]);
    }
    return out.toString();
  }

  Widget _buildSectionTitle(String title, String action) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 22,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: HomePalette.text,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
        if (action.isNotEmpty)
          GestureDetector(
            onTap: () {
              setState(() {
                _showAllFeatures = !_showAllFeatures;
              });
            },
            child: Text(
              _showAllFeatures ? 'إخفاء' : action,
              style: TextStyle(
                color: AppColors.primary,
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDailyContentCards() {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: [
              _buildDailyCard(
                'آية اليوم',
                quran.getVerse(_randomSurah, _randomVerse),
                'سورة ${quran.getSurahNameArabic(_randomSurah)}',
                Icons.menu_book_rounded,
                HomePalette.accent,
              ),
            ],
          ),
        ),
      );
  }

  Widget _buildDailyCard(String title, String content, String subtitle, IconData icon, Color color) {
    return Container(
      decoration: BoxDecoration(
        color: HomePalette.card,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: color.withOpacity(0.08),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => HapticFeedback.lightImpact(),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: color.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(icon, color: color, size: 15),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            title,
                            style: TextStyle(
                              color: color,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              fontFamily: 'Cairo',
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Builder(
                            builder: (ctx) => GestureDetector(
                              onTap: () {
                                final box = ctx.findRenderObject() as RenderBox?;
                                final Rect? origin = box != null && box.hasSize
                                    ? box.localToGlobal(Offset.zero) & box.size
                                    : null;
                                Share.share(
                                  '$content\n\n[$subtitle]\nتطبيق ${AppStrings.appName}\n${AppStrings.appStoreLink}',
                                  sharePositionOrigin: origin,
                                );
                              },
                              child: Icon(Icons.share_rounded, size: 16, color: color.withOpacity(0.5)),
                            ),
                          ),
                          const SizedBox(width: 14),
                          GestureDetector(
                            onTap: _refreshRandomContent,
                            child: Icon(Icons.refresh_rounded, size: 16, color: color.withOpacity(0.5)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: HomePalette.sunken,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      content,
                      style: TextStyle(
                        fontSize: title.contains('آية') ? 15 : 13,
                        height: 1.6,
                        color: HomePalette.text,
                        fontFamily: title.contains('آية') ? 'UthmanicHafs13' : 'Cairo',
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.center,
                    child: Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 10,
                        color: color.withOpacity(0.5),
                        fontFamily: 'Cairo',
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}