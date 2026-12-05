import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'logic/mushaf_controller.dart';
import 'logic/quran_audio_controller.dart';
import 'widgets/quran_page_widget.dart';
import 'tasmee_screen.dart';
import 'data/page_surah_map.dart';
import '../../core/constants/app_colors.dart';
import '../../shared/widgets/glass_container.dart';
import '../../core/services/sleep_timer_service.dart';
import '../../shared/widgets/sleep_timer_dialog.dart';

class MushafScreen extends StatefulWidget {
  final int initialPage;
  const MushafScreen({super.key, this.initialPage = 1});

  @override
  State<MushafScreen> createState() => _MushafScreenState();
}

class _MushafScreenState extends State<MushafScreen> {
  late PageController _pageController;
  bool _showAppBar = true;
  bool _isTransitionFinished = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialPage - 1);
    
    // استخدام النسخ الموجودة بالفعل لتقليل استهلاك المعالج عند الفتح
    final controller = Get.find<MushafController>();
    if (!Get.isRegistered<QuranAudioController>()) {
      Get.put(QuranAudioController());
    }
    
    controller.currentPage.value = widget.initialPage;

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    // تأجيل بناء الصفحات الثقيلة قليلاً لضمان نعومة حركة الانتقال
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {
          _isTransitionFinished = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<MushafController>();
    final audioController = Get.find<QuranAudioController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _showAppBar
          ? AppBar(
        backgroundColor: const Color(0xFFFEFBF6),
        elevation: 0,
        foregroundColor: Colors.black,
        title: Obx(() => Text(
          'الصفحة ${controller.currentPage.value}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'cairo'),
        )),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'تسميع',
            icon: const Icon(Icons.auto_stories_rounded),
            onPressed: () {
              final page = controller.currentPage.value;
              if (page < 1) return;
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => TasmeeScreen(pageNumber: page),
              ));
            },
          ),
          Obx(() {
            final bool isSaved = controller.hasFasil(controller.currentPage.value);
            return IconButton(
              tooltip: 'حفظ الفاصل',
              icon: Icon(
                isSaved ? Icons.bookmark_added_rounded : Icons.bookmark_add_outlined,
                color: isSaved ? Colors.green : (controller.isDarkMode.value ? Colors.white : AppColors.textDark),
              ),
              onPressed: () {
                final page = controller.currentPage.value;
                if (page < 1) return;
                final info = PageSurahMap.getPageInfo(page);
                final surahName = info['surah'] ?? 'صفحة';
                
                if (isSaved) {
                  controller.removeFasilByPage(page);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('تم إزالة الفاصل', textAlign: TextAlign.center),
                      backgroundColor: Colors.redAccent,
                      duration: Duration(seconds: 1),
                    ),
                  );
                } else {
                  controller.addFasil(page, 'سورة $surahName (ص $page)');
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('تم حفظ الفاصل بنجاح', textAlign: TextAlign.center),
                      backgroundColor: Colors.green,
                      duration: Duration(seconds: 1),
                    ),
                  );
                }
              },
            );
          }),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => _showSettings(context, controller),
          ),
          Obx(() => IconButton(
            icon: Icon(controller.isDarkMode.value
                ? Icons.light_mode
                : Icons.dark_mode),
            onPressed: controller.toggleTheme,
          )),
        ],
      )
          : null,
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => setState(() => _showAppBar = !_showAppBar),
        child: Stack(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 650),
                child: PageView.builder(
                  controller: _pageController,
                  reverse: false,
                  itemCount: 605,
                    physics: const BouncingScrollPhysics(),
                    allowImplicitScrolling: false,
                    onPageChanged: (index) {
                      if (index == 0) {
                        controller.currentPage.value = 0;
                      } else {
                        controller.onPageChanged(index - 1);
                      }
                    },
                    itemBuilder: (context, index) {
                      if (!_isTransitionFinished) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (index == 0) {
                        return _buildCoverPage();
                      }
                      return RepaintBoundary(
                        child: QuranPageWidget(pageNumber: index),
                      );
                    },
                  ),
              ),
            ),
            Obx(() => audioController.currentSurah.value != 0
                ? Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: _buildAudioPlayer(audioController),
                ),
              ),
            )
                : const SizedBox.shrink()),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverPage() {
    return Container(
      color: const Color(0xFF1A1200),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/quran.jpg',
            fit: BoxFit.cover,
          ),
          Container(
            color: Colors.black.withOpacity(0.2),
          ),
          const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'القُرآنُ الكريمُ',
                  style: TextStyle(
                    fontFamily: 'cairo',
                    fontSize: 40,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFD4AF37),
                    shadows: [
                      Shadow(
                          color: Colors.black,
                          blurRadius: 10,
                          offset: Offset(2, 2))
                    ],
                  ),
                ),
                SizedBox(height: 20),
                Text(
                  'برواية حفص عن عاصم',
                  style: TextStyle(
                    fontFamily: 'cairo',
                    fontSize: 18,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAudioPlayer(QuranAudioController audio) {
    final timerService = Get.find<SleepTimerService>();

    return GlassContainer(
      opacity: 0.8,
      blur: 20,
      borderRadius: 24,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Obx(() => Row(
          children: [
            IconButton(
              icon: const Icon(Icons.skip_previous_rounded, size: 22, color: AppColors.primary),
              onPressed: audio.playPreviousAyah,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
            IconButton(
              icon: audio.isLoading.value
                  ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(
                  audio.isPlaying.value
                      ? Icons.pause_circle_filled
                      : Icons.play_circle_fill,
                  size: 38,
                  color: AppColors.primary),
              onPressed: audio.togglePlay,
            ),
            IconButton(
              icon: const Icon(Icons.skip_next_rounded, size: 22, color: AppColors.primary),
              onPressed: audio.playNextAyah,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'آية ${audio.currentAyah.value}',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      if (timerService.isActive)
                        Text(
                          timerService.formattedRemainingTime,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: audio.progress.value,
                    backgroundColor: Colors.black12,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primary),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                timerService.isActive ? Icons.timer_rounded : Icons.timer_outlined,
                size: 20,
                color: timerService.isActive ? AppColors.primary : Colors.grey,
              ),
              onPressed: () => SleepTimerDialog.show(context),
            ),
            IconButton(
              icon: const Icon(Icons.close_rounded,
                  size: 20, color: Colors.grey),
              onPressed: audio.stop,
            ),
          ],
        )),
      ),
    );
  }

  void _showSettings(BuildContext context, MushafController controller) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('حجم الخط',
                style: TextStyle(fontWeight: FontWeight.w900)),
            Obx(() => Slider(
              value: controller.fontSize.value,
              min: 18,
              max: 32,
              onChanged: (val) => controller.updateFontSize(val),
              activeColor: AppColors.primary,
            )),
          ],
        ),
      ),
    );
  }
}