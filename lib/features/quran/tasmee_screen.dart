import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:quran/quran.dart' as quran;
import 'logic/mushaf_controller.dart';
import 'logic/tasmee_controller.dart';
import 'logic/tasmee_dependencies.dart';
import 'widgets/quran_page_widget.dart';
import 'widgets/tasmee_surah_chips.dart';
import 'widgets/swipe_page_view.dart';
import '../../core/constants/app_colors.dart';

/// شاشة التسميع: تعرض الآيات وأرقامها، وتكشف الكلمات فور نطقها كلمة بكلمة.
///
/// الصفحة ممكن يكون فيها أكتر من سورة، ففيه اختيار فوق: «الصفحة كلها» أو سورة
/// واحدة بس من اللي في الصفحة. ولما يخلص صفحة، اللي بعدها بتتقلب لوحدها مرة
/// واحدة عشان يكمّل من غير ما يسحب.
class TasmeeScreen extends StatefulWidget {
  final int pageNumber;

  /// وضع «تسميع سورة»: التسميع لآيات السورة دي بس، صفحة ورا صفحة، ويقف عند
  /// آخر آية فيها. null = تسميع الصفحة زي ما هو.
  final int? surah;

  const TasmeeScreen({super.key, required this.pageNumber, this.surah});

  @override
  State<TasmeeScreen> createState() => _TasmeeScreenState();
}

class _TasmeeScreenState extends State<TasmeeScreen> {
  /// كل صفحات المصحف في وضع الصفحة، وصفحات السورة بس في وضع «تسميع سورة».
  late List<int> _pages;
  late PageController _pageController;

  /// كنترولر لكل صفحة اتفتحت، عشان الرجوع لصفحة يحافظ على اللي اتقرأ فيها.
  final Map<int, TasmeeController> _controllers = {};

  int _pageIndex = 0;
  bool _surahDone = false;

  /// السورة اللي بنسمّعها دلوقتي، أو null لو الصفحة كلها.
  int? _surah;

  /// بعد قلب تلقائي: نكمّل السماع على الصفحة الجديدة لو كان شغال.
  bool _continueListening = false;

  bool get _isSurahMode => _surah != null;

  int get _pageNumber => _pages[_pageIndex];

  TasmeeController get _tasmee => _controllerFor(_pageNumber);

  @override
  void initState() {
    super.initState();
    // لازم قبل أول build: الشاشة بتقرأ QuranAudioController من صفحة المصحف.
    ensureTasmeeDependencies();

    _surah = widget.surah;
    _pages = tasmeePages(surah: _surah, pageNumber: widget.pageNumber);
    _pageIndex = tasmeePageIndex(_pages, widget.pageNumber);
    _pageController = PageController(initialPage: _pageIndex);
    _controllerFor(_pageNumber);
  }

  TasmeeController _controllerFor(int page) {
    final existing = _controllers[page];
    if (existing != null) return existing;
    final created = TasmeeController(page, surah: _surah)..load();
    // آخر الصفحة: نقلب على اللي بعدها لوحدنا مرة واحدة.
    created.passageDone.listen((done) {
      if (done && mounted) _onPageDone(page);
    });
    _controllers[page] = created;
    return created;
  }

  /// تغيير اللي بيتسمّع: الصفحة كلها أو سورة واحدة منها.
  void _setScope(int? surah) {
    if (surah == _surah) return;
    final page = _pageNumber;
    for (final c in _controllers.values) {
      c.stop();
      c.dispose();
    }
    _controllers.clear();

    final pages = tasmeePages(surah: surah, pageNumber: page);
    final index = tasmeePageIndex(pages, page);
    final old = _pageController;
    setState(() {
      _surah = surah;
      _pages = pages;
      _pageIndex = index;
      _surahDone = false;
    });
    _pageController = PageController(initialPage: index);
    // الـ PageView القديم بيتشال في نفس الـ build، فبنستنى الفريم يخلص.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    _controllerFor(pages[index]);
  }

  /// صفحة خلصت: نقلب على اللي بعدها لوحدنا (مرة واحدة).
  void _onPageDone(int page) {
    if (page != _pageNumber) return;
    if (_pageIndex + 1 < _pages.length) {
      final wasListening = _controllers[page]?.listening.value ?? false;
      _continueListening = wasListening;
      _pageController.animateToPage(
        _pageIndex + 1,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOut,
      );
      return;
    }
    if (_isSurahMode) setState(() => _surahDone = true);
  }

  /// قلب الصفحة: الصفحة اللي بنسيبها بتقفل المايك والصوت بتاعها.
  void _onPageChanged(int index) {
    for (final entry in _controllers.entries) {
      if (entry.key != _pages[index]) {
        entry.value.stop();
        entry.value.stopSurahAudio();
      }
    }
    setState(() {
      _pageIndex = index;
      _surahDone = false;
    });
    final next = _controllerFor(_pages[index]);
    if (_continueListening) {
      _continueListening = false;
      // بنستنى الجلسة اللي فاتت تسيب المايك قبل ما نفتح واحدة جديدة.
      Future.delayed(const Duration(milliseconds: 800),
          () => _startWhenReady(next));
    }
  }

  /// بيكمّل السماع على صفحة لسه بتتجهّز.
  void _startWhenReady(TasmeeController c, [int tries = 0]) {
    if (!mounted) return;
    if (c.loading.value) {
      if (tries >= 20) return;
      Future.delayed(const Duration(milliseconds: 300),
          () => _startWhenReady(c, tries + 1));
      return;
    }
    if (!c.listening.value) c.start();
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _pageController.dispose();
    super.dispose();
  }

  /// شرايط اختيار اللي بيتسمّع: بتظهر بس لما الصفحة فيها أكتر من سورة.
  Widget _buildScopeBar(bool dark) {
    if (widget.surah != null) return const SizedBox.shrink();
    final data = quran.getPageData(_pageNumber);
    if (data.length < 2) return const SizedBox.shrink();

    Widget chip(String label, int? surah, {bool withMic = false}) {
      final selected = _surah == surah;
      return ChoiceChip(
        avatar: withMic
            ? Icon(Icons.mic_rounded,
                size: 16,
                color: selected ? AppColors.primary : AppColors.textGrey)
            : null,
        label: Text(
          label,
          style: const TextStyle(
            fontFamily: 'cairo',
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        selected: selected,
        onSelected: (_) => _setScope(surah),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          Text(
            'تسميع:',
            style: TextStyle(
              fontFamily: 'cairo',
              fontSize: 12,
              color: AppColors.textGrey,
            ),
          ),
          chip('الصفحة كلها', null),
          for (final e in data)
            chip(quran.getSurahNameArabic(e['surah'] as int), e['surah'] as int,
                withMic: true),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    final mushaf = Get.find<MushafController>();
    final dark = mushaf.isDarkMode.value;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.quranPage,
        elevation: 0,
        foregroundColor: AppColors.textDark,
        centerTitle: true,
        title: Text(
          _isSurahMode
              ? 'تسميع سورة ${quran.getSurahNameArabic(_surah!)}'
                  '${_pages.length > 1 ? ' - صفحة $_pageNumber' : ''}'
              : 'تسميع - صفحة $_pageNumber',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, fontFamily: 'cairo'),
        ),
        actions: [
          IconButton(
            tooltip: 'إعادة التسميع',
            icon: const Icon(Icons.refresh),
            onPressed: _tasmee.reset,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildScopeBar(dark),
            TasmeeSurahChips(tasmee: _tasmee),
            Expanded(
              child: SwipePageView(
                controller: _pageController,
                currentIndex: _pageIndex,
                itemCount: _pages.length,
                onPageChanged: _onPageChanged,
                // الصفحة اللي عليها الدور هي اللي بتتسمّع؛ اللي حواليها بتتعرض
                // كصفحة مصحف عادية لحد ما تنقلب عليها.
                itemBuilder: (context, i) {
                  final page = _pages[i];
                  return QuranPageWidget(
                    pageNumber: page,
                    tasmee: i == _pageIndex ? _controllerFor(page) : null,
                  );
                },
              ),
            ),
            Obx(() {
              final msg = _tasmee.message.value;
              final hasError = _tasmee.errorPos.value != null;
              final correctWord = _tasmee.correctWordForError;
              final ayahText = _tasmee.ayahTextAtError;
              final heardWord = _tasmee.heard.value;

              return Container(
                color: AppColors.quranPage,
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.42,
                ),
                child: SingleChildScrollView(
                  child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_surahDone) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          'ما شاء الله، أتممت تسميع سورة '
                          '${quran.getSurahNameArabic(_surah!)} 🎉',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontFamily: 'cairo',
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ),
                    ],
                    if (hasError) ...[
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Colors.redAccent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.redAccent.withOpacity(0.3)),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 20),
                                const SizedBox(width: 6),
                                Text(
                                  'تنبيه كلمة خاطئة',
                                  style: TextStyle(
                                    fontFamily: 'cairo',
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.redAccent[700],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 12,
                              runSpacing: 4,
                              children: [
                                Text(
                                  'الكلمة الصحيحة: $correctWord',
                                  style: const TextStyle(
                                    fontFamily: 'AmiriQuran',
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green,
                                  ),
                                ),
                                if (heardWord.isNotEmpty)
                                  Text(
                                    '| المسموع: $heardWord',
                                    style: const TextStyle(
                                      fontFamily: 'cairo',
                                      fontSize: 14,
                                      color: Colors.redAccent,
                                    ),
                                  ),
                              ],
                            ),
                            if (ayahText.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                ayahText,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'AmiriQuran',
                                  fontSize: 17,
                                  color: AppColors.textDark,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ] else if (msg.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          msg,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'cairo',
                            fontSize: 13,
                            color: AppColors.textGrey,
                          ),
                        ),
                      ),
                    ],

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (hasError) ...[
                          FilledButton.icon(
                            onPressed: _tasmee.replayErrorAyah,
                            icon: const Icon(Icons.replay_rounded),
                            label: const Text(
                              'إعادة الآية بصوت القارئ',
                              style: TextStyle(fontFamily: 'cairo', fontWeight: FontWeight.bold),
                            ),
                            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryFill),
                          ),
                        ] else ...[
                          FilledButton.icon(
                            onPressed: _tasmee.loading.value ||
                                    !_tasmee.engineAvailable
                                ? null
                                : (_tasmee.listening.value
                                    ? _tasmee.stop
                                    : _tasmee.start),
                            icon: Icon(_tasmee.listening.value ? Icons.stop : Icons.mic),
                            label: Text(
                              _tasmee.listening.value ? 'إيقاف الميكروفون' : 'ابدأ التسميع كلمة بكلمة',
                              style: const TextStyle(fontFamily: 'cairo', fontWeight: FontWeight.bold),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: _tasmee.listening.value ? Colors.redAccent : AppColors.primaryFill,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            ),
                          ),
                        ],
                      ],
                    ),
                    // زرار التخطي: بيعدّي الكلمة اللي واقف عليها وكمّل، من غير
                    // ما يوقف التسميع ولا يعيد الآية.
                    if (_tasmee.listening.value && !hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: OutlinedButton.icon(
                          onPressed: _tasmee.skipWord,
                          icon: const Icon(Icons.skip_next_rounded, size: 18),
                          label: const Text(
                            'تخطي الكلمة',
                            style: TextStyle(
                                fontFamily: 'cairo',
                                fontSize: 13,
                                fontWeight: FontWeight.bold),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.gold,
                            side: BorderSide(
                                color: AppColors.gold.withOpacity(0.6)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 8),
                          ),
                        ),
                      ),
                    TextButton.icon(
                      onPressed:
                          _tasmee.loading.value ? null : _tasmee.revealNextAyah,
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      label: const Text(
                        'مش فاكر؟ ورّيني الآية',
                        style: TextStyle(fontFamily: 'cairo', fontSize: 13),
                      ),
                    ),
                    if (!_tasmee.engineAvailable)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'محرك التسميع مش متاح في النسخة دي — الصفحة بتتقري عادي',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'cairo',
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    // زرار فحص المحرك أداة تطوير: بيبان في نسخ التطوير بس،
                    // ومش بيبان أصلاً لو المحرك مش متاح.
                    if (kDebugMode && _tasmee.engineAvailable)
                      TextButton.icon(
                        onPressed:
                            _tasmee.listening.value ? null : _tasmee.selfTest,
                        icon: const Icon(Icons.science_outlined, size: 18),
                        label: const Text(
                          'فحص المحرك (من غير مايك)',
                          style: TextStyle(fontFamily: 'cairo', fontSize: 12),
                        ),
                      ),
                  ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
