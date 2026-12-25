import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import 'data/page_surah_map.dart';
import 'widgets/quran_page_widget.dart';
import 'logic/mushaf_controller.dart';
import 'logic/quran_audio_controller.dart';
import 'logic/reader_correction_mixin.dart';
import 'widgets/reader_correction_bar.dart';
import 'tasmee_screen.dart';
import '../khatmah/data/khatmah_model.dart';
import '../khatmah/logic/khatmah_controller.dart';
import '../../core/services/sleep_timer_service.dart';
import '../../shared/widgets/sleep_timer_dialog.dart';
import '../../shared/widgets/glass_container.dart';

class MushafReader extends StatefulWidget {
  final int initialPage;
  final String? khatmahId;

  /// يفتح على آخر صفحة وقف عليها القارئ جوه ورد النهاردة بدل `initialPage`.
  final bool resume;
  const MushafReader({
    super.key,
    this.initialPage = 1,
    this.khatmahId,
    this.resume = false,
  });

  @override
  State<MushafReader> createState() => _MushafReaderState();
}

class _MushafReaderState extends State<MushafReader>
    with ReaderCorrectionMixin<MushafReader> {
  late PageController _pageController;
  late int _currentPage;
  late Box _settingsBox;

  @override
  void initState() {
    super.initState();
    // المصحف ٦٠٤ صفحات، والقفل عند نهاية ورد النهاردة بيخص جلسة الختمة بس
    // (اللي بتيجي بـ khatmahId من شاشة الختمة). أي مدخل تاني — فهرس السور،
    // الأجزاء، آخر قراءة، /mushaf/50 — بيفتح الصفحة اللي اتطلبت بالظبط.
    _settingsBox = Hive.box('settings');
    _currentPage = (widget.resume ? _resumePage() : widget.initialPage)
        .clamp(1, _wardCapPage ?? 604);

    _pageController = PageController(initialPage: _currentPage - 1);

    if (!Get.isRegistered<MushafController>()) {
      Get.put(MushafController(), permanent: true);
    }
    if (!Get.isRegistered<QuranAudioController>()) {
      Get.put(QuranAudioController(), permanent: true);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.find<MushafController>().currentPage.value = _currentPage;
    });
  }

  @override
  void dispose() {
    disposeReader();
    if (Get.isRegistered<QuranAudioController>()) {
      Get.find<QuranAudioController>().stop();
    }
    _pageController.dispose();
    super.dispose();
  }

  /// الختمة اللي بنشتغل عليها: بس الختمة اللي جاية من كارتها/شاشتها.
  ///
  /// المصحف اللي بيتفتح من غير `khatmahId` (فهرس السور، الأجزاء، آخر قراءة،
  /// /mushaf) قراءة حرة: بيفتح السورة اللي اختارها من أولها، ومفيش قفل عند
  /// نهاية ورد النهاردة، ومفيش تسجيل لموقع الختمة — عشان قراءة سورة تانية
  /// ما تسحبوش لصفحة الختمة ولا تأثر فيها.
  KhatmahModel? get _currentKhatmah {
    if (widget.khatmahId == null) return null;
    if (!Get.isRegistered<KhatmahController>()) return null;
    final controller = Get.find<KhatmahController>();
    final index =
        controller.khatmat.indexWhere((k) => k.id == widget.khatmahId);
    return index == -1 ? null : controller.khatmat[index];
  }

  /// آخر صفحة مسموح بيها النهاردة = نهاية ورد النهاردة — جوه جلسة الختمة بس.
  ///
  /// الورد علامة على حصة اليوم، والقفل ده هو اللي بيوقّفه عند حصته. بكرة
  /// `targetPageForToday` بيتحرك لوحده فيفتح ورد جديد (٤٢ → ٦١ ...).
  /// برّه جلسة الختمة بيرجع null، فالمصحف بيبقى مفتوح لآخره (٦٠٤).
  int? get _wardCapPage {
    final khatmah = _currentKhatmah;
    if (khatmah == null) return null;
    final end = khatmah.wardRecordedToday
        ? (khatmah.todayWardEnd ?? khatmah.targetPageForToday)
        : khatmah.targetPageForToday;
    return end.clamp(1, 604);
  }

  /// عدد الصفحات المتاحة للقلب: حد الورد، ومش أقل من الصفحة الحالية عشان
  /// الـPageView ما يقعش لو دخل على صفحة بعد الحد.
  int get _pageCount {
    final cap = _wardCapPage ?? 604;
    return cap < _currentPage ? _currentPage : cap;
  }

  /// نهاية ورد النهاردة — بتستخدم لشريط التقدم بس (مش للقفل).
  int? get _todayTargetPage {
    if (widget.khatmahId == null) return null;
    if (!Get.isRegistered<KhatmahController>()) return null;
    final kController = Get.find<KhatmahController>();
    final idx = kController.khatmat.indexWhere((k) => k.id == widget.khatmahId);
    if (idx == -1) return null;
    return kController.khatmat[idx].targetPageForToday;
  }

  /// آخر صفحة وقف عليها: من ورد الختمة لو فيه ختمة، وإلا من إعدادات المصحف.
  int _resumePage() {
    final khatmah = _currentKhatmah;
    if (khatmah != null) return khatmah.resumePage;
    final saved = _settingsBox.get('last_quran_page');
    if (saved is int) return saved.clamp(1, 604);
    return widget.initialPage.clamp(1, 604);
  }

  void _onPageChanged(int index) {
    if (!mounted) return;
    int newPage = index + 1;
    // وصل لآخر صفحة في ورد النهاردة: الشريط اللي تحت بيقول كده وبيسمح
    // يكمل ورد كمان لو حابب (مفيش تقليب من غير اختيار).

    onReaderPageChanged(newPage);
    setState(() => _currentPage = newPage);
    // الموقع بس: الصفحة اللي واقف عليها ما بتتحسبش مقروءة، والتطبيق ما
    // بيقدّمش لوحده. التسجيل بس لما يدوس «أتممت الورد» أو «أتممت القراءة».
    _settingsBox.put('last_quran_page', _currentPage);
    final active = _currentKhatmah;
    if (active != null) {
      Get.find<KhatmahController>().noteReadingPosition(active.id, newPage);
    } else if (Get.isRegistered<KhatmahController>()) {
      // قراءة حرة (فهرس السور، الأجزاء، آخر قراءة): الصفحة بتتسجل في عدّاد
      // «صفحات مقروءة» بس، والختمة ما بتتلمسش خالص.
      Get.find<KhatmahController>().noteFreeReadingPage(newPage);
    }

    Get.find<MushafController>().onPageChanged(index);
  }

  /// الختمة اللي بنسجّل فيها: اللي القارئ جاي من شاشتها، أو أول ختمة لسه
  /// ما خلصتش.
  /// الختمة اللي بنسجّل فيها — نفس الختمة اللي القفل شغال عليها.
  KhatmahModel? get _khatmahForReading => _currentKhatmah;

  void _markCurrentPageRead() {
    final khatmah = _khatmahForReading;
    if (khatmah == null) {
      _toast('مفيش ختمة مفتوحة تتسجل فيها الصفحة');
      return;
    }
    final int page = _currentPage.clamp(1, 604);
    final controller = Get.find<KhatmahController>();
    final bool changed = controller.updateProgress(khatmah.id, page);
    setState(() {});

    // الختمة خلصت (٦٠٤ صفحات): مفيش صفحة بعد كده، فبنقول له إنه ختم.
    KhatmahModel? after;
    for (final k in controller.khatmat) {
      if (k.id == khatmah.id) {
        after = k;
        break;
      }
    }
    if (after != null && after.isComplete) {
      _showKhatmahDoneDialog(khatmah.id);
      return;
    }

    _toast(changed
        ? 'اتسجلت صفحة $page في الختمة'
        : 'صفحة $page متسجلة خلاص في الختمة');
  }

  /// شريط نهاية ورد النهاردة: بيقول إن الورد خلص، وفيه زرار «كمّل ورد كمان»
  /// بيوسّع الحد بورد إضافي كل ضغطة (٢٠ صفحة) لحد آخر المصحف.
  Widget _buildWardEndBar() {
    final khatmah = _currentKhatmah;
    final int cap = _wardCapPage ?? 604;
    final String range = khatmah != null &&
            khatmah.wardRecordedToday &&
            khatmah.todayWardStart != null
        ? ' (من ${khatmah.todayWardStart} إلى $cap)'
        : ' (لحد صفحة $cap)';
    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(18),
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                'خلص ورد النهاردة$range',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 12,
                  color: AppColors.textDark,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: _finishWardHere,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryFill,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'أتممت الورد',
                style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12,
                    fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// «أتممت الورد» من جوه المصحف: بيسجّل الورد الحالي ويفتح اللي بعده في
  /// نفس اليوم — نفس اللي بيحصل من كارت الختمة.
  void _finishWardHere() {
    final khatmah = _currentKhatmah;
    if (khatmah == null) return;
    final outcome =
        Get.find<KhatmahController>().finishTodayPortion(khatmah.id);
    if (!mounted) return;
    setState(() {});
    if (outcome != null) {
      _toast('اتفتح الورد الجاي من ${outcome.nextStart} إلى ${outcome.nextEnd}');
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text, style: const TextStyle(fontFamily: 'Cairo')),
      duration: const Duration(seconds: 2),
    ));
  }

  /// خلص المصحف كله: رسالة إتمام الختمة، وبعدها يرجع لصفحة الختمة اللي
  /// بقت بتعرض «ابدأ ختمة جديدة».
  void _showKhatmahDoneDialog(String khatmahId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: AppColors.surface,
        title: Text(
          'تم بحمد الله',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'cairo',
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
            fontSize: 20,
          ),
        ),
        content: Text(
          'أتممت ختمة القرآن كاملة.\nتقبل الله منك، واجعل القرآن ربيع قلبك.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'cairo',
            fontSize: 15,
            height: 1.8,
            color: AppColors.textDark,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
            onPressed: () {
              // نفس مسار إتمام الختمة اللي في صفحة الختمة: بتتشال من
              // القائمة وعدّاد «ختمات مكتملة» بيزيد واحد.
              Get.find<KhatmahController>().completeKhatmah(khatmahId);
              Navigator.of(dialogContext).pop();
              Navigator.of(context).maybePop();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryFill,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 12),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
            ),
            child: const Text('تقبل الله',
                style: TextStyle(
                    fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showFinishedWirdDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        backgroundColor: AppColors.surface,
        title: Text(
          'تم بحمد الله',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'cairo',
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
            fontSize: 20,
          ),
        ),
        content: Text(
          'لقد أتممت ورد اليوم بنجاح\nتقبل الله طاعتك',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: 'cairo',
            fontSize: 15,
            height: 1.8,
            color: AppColors.textDark,
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(
            onPressed: () {
              if (Get.isRegistered<KhatmahController>()) {
                final kController = Get.find<KhatmahController>();
                final idx = kController.khatmat.indexWhere((k) => k.id == widget.khatmahId);
                if (idx != -1) {
                  final khatmah = kController.khatmat[idx];
                  // ✅ لا تقم بإنهاء الورد أوتوماتيكياً إذا كان المستخدم قد وصل للهدف يدوياً بالفعل
                  // هذا يمنع "قفزة" الورد للجزء التالي
                  if (khatmah.lastReadPage < khatmah.targetPageForToday) {
                    kController.finishTodayPortion(widget.khatmahId!);
                  }
                }
              }
              Navigator.pop(context); // Close dialog
              Navigator.pop(context); // Close reader
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryFill,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 12),
            ),
            child: const Text(
              'العودة للرئيسية',
              style: TextStyle(
                fontFamily: 'cairo',
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddFasilDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إضافة فاصل',
            textAlign: TextAlign.right,
            style: TextStyle(fontFamily: 'Cairo')),
        content: TextField(
          controller: controller,
          textAlign: TextAlign.right,
          decoration: const InputDecoration(
              hintText: 'اسم الفاصل (مثلاً: ورد اليوم)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                Get.find<MushafController>()
                    .addFasil(_currentPage, controller.text);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تمت إضافة الفاصل')));
              }
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  bool _shouldShowFinishButton() {
    if (widget.khatmahId == null) return false;
    if (!Get.isRegistered<KhatmahController>()) return false;
    final controller = Get.find<KhatmahController>();
    final index =
    controller.khatmat.indexWhere((k) => k.id == widget.khatmahId);
    if (index == -1) return false;
    final khatmah = controller.khatmat[index];
    return _currentPage >= khatmah.targetPageForToday;
  }

  void _showKhatmahDuaDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        title: Text(
          'دعاء ختم القرآن',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
              color: AppColors.primary),
        ),
        content: const SingleChildScrollView(
          child: Text(
            'اللَّهُمَّ ارْحَمْنِي بالقُرْءَانِ وَاجْعَلهُ لِي إِمَاماً وَنُوراً وَهُدًى وَرَحْمَةً * اللَّهُمَّ ذَكِّرْنِي مِنْهُ مَانَسِيتُ وَعَلِّمْنِي مِنْهُ مَاجَهِلْتُ وَارْزُقْنِي تِلاَوَتَهُ آنَاءَ اللَّيْلِ وَأَطْرَافَ النَّهَارِ وَاجْعَلْهُ لِي حُجَّةً يَارَبَّ العَالَمِينَ',
            textAlign: TextAlign.center,
            style: TextStyle(
                fontFamily: 'AmiriQuran', fontSize: 18, height: 1.6),
          ),
        ),
        actions: [
          Center(
            child: ElevatedButton(
              onPressed: () {
                if (widget.khatmahId != null && Get.isRegistered<KhatmahController>()) {
                  Get.find<KhatmahController>().completeKhatmah(widget.khatmahId!);
                }
                Navigator.pop(context);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryFill,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15))),
              child: const Text('تقبل الله منّا ومنكم',
                  style:
                  TextStyle(fontFamily: 'Cairo', color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    final info = PageSurahMap.getPageInfo(_currentPage);
    final target = _todayTargetPage;

    double wirdProgress = 0.0;
    int startPage = widget.initialPage;

    if (target != null) {
      int totalToRead = target - startPage;
      if (totalToRead > 0) {
        wirdProgress =
            ((_currentPage - startPage) / totalToRead).clamp(0.0, 1.0);
      } else if (_currentPage >= target) {
        wirdProgress = 1.0;
      }
    }

    return Scaffold(
      backgroundColor:
      AppColors.quranPage,
      appBar: AppBar(
        backgroundColor:
        AppColors.quranPage,
        elevation: 0,
        toolbarHeight: 45, // تقليل ارتفاع التولبار لتوفير مساحة
        centerTitle: true,
        iconTheme:
        IconThemeData(color: AppColors.textDark, size: 20),
        actions: [
          // «أتممت القراءة» فوق خالص جمب اسم السورة: قبل كده كانت عايمة
          // فوق الآيات في آخر الصفحة وبتغطي النص اللي تحتها.
          if (_khatmahForReading != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 4),
              child: TextButton.icon(
                onPressed: _markCurrentPageRead,
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const Text(
                  'أتممت القراءة',
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 11,
                      fontWeight: FontWeight.bold),
                ),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primaryFill,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          IconButton(
            tooltip: readerWanted
                ? 'إيقاف القراءة مع التصحيح'
                : 'قراءة مع التصحيح',
            icon: Icon(
              readerWanted ? Icons.stop_circle_rounded : Icons.mic_rounded,
              color: readerWanted ? Colors.redAccent : AppColors.textDark,
            ),
            onPressed: () => toggleReader(_currentPage),
          ),
          Obx(() {
            final controller = Get.find<MushafController>();
            final bool isSaved = controller.hasFasil(_currentPage);
            
            return IconButton(
              icon: Icon(
                isSaved ? Icons.bookmark_added_rounded : Icons.bookmark_add_outlined,
                color: isSaved 
                    ? Colors.green 
                    : (AppColors.textDark),
              ),
              onPressed: () {
                final info = PageSurahMap.getPageInfo(_currentPage);
                final surahName = info['surah'] ?? 'صفحة';
                
                if (isSaved) {
                  controller.removeFasilByPage(_currentPage);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('تم إزالة الفاصل', textAlign: TextAlign.center),
                      backgroundColor: Colors.redAccent,
                      duration: Duration(seconds: 1),
                    ),
                  );
                } else {
                  controller.addFasil(_currentPage, 'سورة $surahName (ص $_currentPage)');
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('تم حفظ الفاصل بنجاح', textAlign: TextAlign.center),
                      backgroundColor: Colors.green,
                      duration: Duration(seconds: 1),
                    ),
                  );
                }
              },
            );
          }),
        ],
        title: Column(
          children: [
            Text(
              info['surah'] ?? '',
              style: TextStyle(
                color: AppColors.textDark,
                fontWeight: FontWeight.bold,
                fontSize: 16,
                fontFamily: 'Cairo',
              ),
            ),
            Text(
              'الجزء ${info['juz']} • صفحة $_currentPage',
              style: TextStyle(
                color: AppColors.textGrey,
                fontSize: 10,
                fontFamily: 'Cairo',
              ),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          // لما شريط «قراءة مع التصحيح» ظاهر، بنسيب مساحة تحته عشان آخر
          // الآيات تبقى قابلة للتمرير — مش مدفونة تحته.
          Padding(
            padding: EdgeInsets.only(
                bottom: readerTasmee != null ? 96 : 0),
            child: PageView.builder(
            controller: _pageController,
            // بيوقف عند نهاية ورد النهاردة (مش ٦٠٥ ومش آخر المصحف)،
            // وبكرة الورد الجديد بيفتح لوحده.
            itemCount: _pageCount,
            reverse: false,
            physics: const CustomPageViewScrollPhysics(),
            onPageChanged: _onPageChanged,
            itemBuilder: (context, index) {
              return QuranPageWidget(
                key: ValueKey(index),
                pageNumber: index + 1,
                tasmee: (readerTasmee != null && index + 1 == readerPage)
                    ? readerTasmee
                    : null,
              );
            },
            ),
          ),
          if (_wardCapPage != null && _currentPage >= (_wardCapPage ?? 604))
            Positioned(
              bottom: 6,
              left: 12,
              right: 12,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: _buildWardEndBar(),
                ),
              ),
            ),
          if (widget.khatmahId != null)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                height: 4,
                color: AppColors.divider,
                child: FractionallySizedBox(
                  alignment: Alignment.centerRight,
                  widthFactor: wirdProgress,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      boxShadow: [
                        BoxShadow(
                            color: AppColors.primary.withOpacity(0.5),
                            blurRadius: 4)
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Obx(() {
            final audioController = Get.find<QuranAudioController>();
            if (audioController.currentSurah.value != 0) {
              return Positioned(
                bottom: readerTasmee != null ? 96 : 20,
                left: 20,
                right: 20,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: _buildAudioPlayer(audioController),
                  ),
                ),
              );
            }
            return const SizedBox.shrink();
          }),
          if (readerTasmee != null)
            Positioned(
              bottom: 16,
              left: 12,
              right: 12,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: ReaderCorrectionBar(
                    tasmee: readerTasmee!,
                    onExit: exitReader,
                  ),
                ),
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
              icon: Icon(Icons.skip_previous_rounded, size: 22, color: AppColors.primary),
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
              icon: Icon(Icons.skip_next_rounded, size: 22, color: AppColors.primary),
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
                          style: TextStyle(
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
                    valueColor:AlwaysStoppedAnimation<Color>(
                        AppColors.primary),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                timerService.isActive ? Icons.timer_rounded : Icons.timer_outlined,
                size: 20,
                color: timerService.isActive ? AppColors.primary : AppColors.textMuted,
              ),
              onPressed: () => SleepTimerDialog.show(context),
            ),
            IconButton(
              icon: Icon(Icons.close_rounded,
                  size: 20, color: AppColors.textMuted),
              onPressed: audio.stop,
            ),
          ],
        )),
      ),
    );
  }
}

class CustomPageViewScrollPhysics extends ScrollPhysics {
  const CustomPageViewScrollPhysics({super.parent});

  @override
  CustomPageViewScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return CustomPageViewScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  double get dragStartDistanceMotionThreshold => 3.5;
}
