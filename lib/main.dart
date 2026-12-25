import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:audio_session/audio_session.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:get/get.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/home/splash_screen.dart';
import 'core/utils/app_router.dart';
import 'core/utils/simple_bloc_observer.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'core/helpers/hive_initializer.dart';
import 'features/quran/logic/mushaf_controller.dart';
import 'features/quran/data/page_surah_map.dart';
import 'core/services/prayer_service.dart';
import 'core/services/notification_service.dart';
import 'features/reminders/logic/zekr_reminder_controller.dart';
import 'features/khatmah/logic/khatmah_controller.dart';
import 'features/quran/logic/player_bar_bloc/player_bar_bloc.dart';
import 'features/quran/logic/player_bloc/player_bloc_bloc.dart';
import 'features/quran/logic/quran_page_player/quran_page_player_bloc.dart';
import 'features/quran/logic/quran_download_controller.dart';
import 'core/services/sleep_timer_service.dart';

import 'features/quran/data/quran_database_service.dart';
import 'features/quran/tasmee/quran_lab_service.dart';
import 'features/widgets/home_widget_service.dart';

// ✅ تعريف الـ instances لضمان تهيئتها بعد الـ Background Init
AudioPlayer get audioPlayer => Get.find<AudioPlayer>();
late PlayerBarBloc playerbarBloc;
late PlayerBlocBloc playerPageBloc;
late QuranPagePlayerBloc quranPagePlayerBloc;

void main() async {
  // 1. ضمان استقرار المحرك
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb) {
    // تهيئة الخلفية الصوتية للتحكم من الستارة وشاشة القفل (للهواتف فقط)
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.ryanheise.bg_audio.channel.audio',
      androidNotificationChannelName: 'تلاوة القرآن الكريم',
      androidNotificationChannelDescription:
          'التحكم في تشغيل القرآن من الستارة وشاشة القفل',
      androidNotificationOngoing: false,
      // أيقونة شريط الحالة لازم تكون أحادية اللون؛ الافتراضي في البلجن
      // mipmap/ic_launcher وكانت لسه أيقونة فلاتر الافتراضية.
      androidNotificationIcon: 'drawable/ic_stat_ghiras',
      notificationColor: Color(0xFF1B4332),
      // السبب الحقيقي لتوقف الصوت بعد قفل الشاشة: من أندرويد 12 ممنوع على
      // التطبيق يرجّع خدمته للـforeground وهو في الخلفية. بالقيمة الافتراضية
      // (true) الخدمة بتخرج من الـforeground عند أول pause — ومقاطعة الصوت
      // وقت القفل بتعمل pause — وبعدها مش بتقدر ترجع، فالنظام بيقتل العملية
      // والصوت بيقف. false يعني الخدمة تفضل foreground والـwake lock متماسك
      // طول ما فيه تشغيل، والتشغيل يكمّل لحد ما المستخدم يوقفه بنفسه.
      androidStopForegroundOnPause: false,
    );

    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.music());

    // تفعيل ميزة العرض حتى حافة الشاشة (Edge-to-Edge) برمجياً
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ));
  }

  // تهيئة تنسيق التاريخ للغة العربية لمنع أخطاء الـ intl
  await initializeDateFormatting('ar', null);

  // 2. تهيئة Hive
  await Hive.initFlutter();
  await Hive.openBox('settings');
  await initHiveValues();

  // مفتاح محرك التسميع: --dart-define وقت البناء، وبعده ملف
  // assets/secrets/quranlab.json لو موجود، والمحفوظ على الجهاز خطة أخيرة.
  await QuranLabService.loadBundledKey();
  QuranLabService.loadStoredKey();

  // وضع العرض لازم يتحدد قبل أي واجهة عشان أول إطار يظهر بالألوان الصح
  if (!Get.isRegistered<ThemeController>()) {
    Get.put(ThemeController(), permanent: true);
  }

  // 3. تهيئة سريعة للـ Blocs وتسجيل الخدمات الأساسية فوراً
  playerbarBloc = PlayerBarBloc();
  playerPageBloc = PlayerBlocBloc();
  quranPagePlayerBloc = QuranPagePlayerBloc();
  Bloc.observer = SimpleBlocObserver();

  // تسجيل الخدمات
  if (!kIsWeb) {
    final notificationService = Get.put(NotificationService(), permanent: true);
    await notificationService.init();
  }

  if (!Get.isRegistered<PrayerService>()) {
    Get.put(PrayerService(), permanent: true);
  }
  if (!Get.isRegistered<ZekrReminderController>()) {
    Get.put(ZekrReminderController(), permanent: true);
  }
  if (!Get.isRegistered<KhatmahController>()) {
    Get.put(KhatmahController(), permanent: true);
  }
  if (!Get.isRegistered<AudioPlayer>()) {
    Get.put(AudioPlayer(), permanent: true);
    // التلاوة لما تخلص: بنوقف التشغيل فورًا. مع androidStopForegroundOnPause
    // = false الخدمة بتفضل foreground ماسكة partial wake lock لحد ما حد
    // يوقف بنفسه، فمن غير السطر ده موبايل سايبه سورة خلصت يفضل ماسك wake lock
    // طول الليل. الإيقاف بيرجّع الخدمة والإشعار والـwake lock.
    audioPlayer.processingStateStream.listen((state) {
      if (state == ProcessingState.completed) {
        audioPlayer.stop().catchError((Object e) {
          debugPrint('stop after completion failed: $e');
        });
      }
    });
  }

  if (!Get.isRegistered<MushafController>()) {
    Get.put(MushafController(), permanent: true);
  }
  if (!Get.isRegistered<QuranDownloadController>()) {
    Get.put(QuranDownloadController(), permanent: true);
  }
  if (!Get.isRegistered<SleepTimerService>()) {
    Get.put(SleepTimerService(), permanent: true);
  }

  
  PageSurahMap.getFullMap();

  // تهيئة Home Widgets
  if (!kIsWeb) {
    await HomeWidgetService.initializeWidgets();
  }

  // 4. تشغيل التطبيق
  runApp(const GhirasApp());
}

class GhirasApp extends StatelessWidget {
  const GhirasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: playerbarBloc),
        BlocProvider.value(value: playerPageBloc),
        BlocProvider.value(value: quranPagePlayerBloc),
      ],
      child: ScreenUtilInit(
        designSize: const Size(375, 812),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (context, child) {
          final themeController = Get.find<ThemeController>();
          // مفيش أي ويدجت فوق MaterialApp: كل حاجة بتبني جواه، فالاتجاه
          // (Directionality) والثيم موجودين لكل شاشة. الـ Stack اللي كان هنا
          // كان بيتبني بره التطبيق من غير Directionality، فوقع الصفحة الحمراء.
          return Obx(
            () => GetMaterialApp.router(
              title: 'غِراس',
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: themeController.mode.value,
              routerDelegate: AppRouter.router.routerDelegate,
              routeInformationParser: AppRouter.router.routeInformationParser,
              routeInformationProvider:
                  AppRouter.router.routeInformationProvider,
              backButtonDispatcher: AppRouter.router.backButtonDispatcher,
              debugShowCheckedModeBanner: false,
              locale: const Locale('ar'),
              builder: (context, child) {
                // ألوان AppColors بتتبع الوضع الفعلي اللي فلاتر اختارته،
                // سواء المستخدم اختار فاتح/داكن أو سايب الاختيار للنظام.
                themeController
                    .syncWithBrightness(Theme.of(context).brightness);
                // وقت تغيير المظهر بنغطي الصفحة بشاشة البداية بتاعة التطبيق
                // نفسها (نفس اللوجو والأنميشن)، جوه MaterialApp عشان تاخد
                // الاتجاه والثيم منه، ومن غير ما تنقل المستخدم للرئيسية.
                return Obx(
                  () => Stack(
                    fit: StackFit.expand,
                    textDirection: TextDirection.rtl,
                    children: [
                      child ?? const SizedBox.shrink(),
                      if (themeController.restarting.value)
                        const SplashScreen(
                          key: ValueKey('restart-splash'),
                          navigateHome: false,
                        ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
