import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:quran/quran.dart' as quran;
import 'logic/mushaf_controller.dart';
import 'logic/tasmee_controller.dart';
import 'logic/tasmee_dependencies.dart';
import 'widgets/quran_page_widget.dart';
import 'widgets/tasmee_surah_chips.dart';
import '../../core/constants/app_colors.dart';

/// شاشة التسميع: تعرض الآيات وأرقامها، وتكشف الكلمات فور نطقها كلمة بكلمة.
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
  late final List<int> _pages;
  late final PageController _pageController;

  /// كنترولر لكل صفحة اتفتحت، عشان الرجوع لصفحة يحافظ على اللي اتقرأ فيها.
  final Map<int, TasmeeController> _controllers = {};

  int _pageIndex = 0;
  bool _surahDone = false;

  /// مسافة السحب الأفقي الحالية، عشان القلب يشتغل بالسحب في كل الحالات.
  double _dragDx = 0;

  bool get _isSurahMode => widget.surah != null;

  int get _pageNumber => _pages[_pageIndex];

  TasmeeController get _tasmee => _controllerFor(_pageNumber);

  @override
  void initState() {
    super.initState();
    // لازم قبل أول build: الشاشة بتقرأ QuranAudioController من صفحة المصحف.
    ensureTasmeeDependencies();

    _pages = tasmeePages(surah: widget.surah, pageNumber: widget.pageNumber);
    _pageIndex = tasmeePageIndex(_pages, widget.pageNumber);
    _pageController = PageController(initialPage: _pageIndex);
    _controllerFor(_pageNumber);
  }

  TasmeeController _controllerFor(int page) {
    final existing = _controllers[page];
    if (existing != null) return existing;
    final created = TasmeeController(page, surah: widget.surah)..load();
    if (_isSurahMode) {
      created.passageDone.listen((done) {
        if (done && mounted) _onPageDone(page);
      });
    }
    _controllers[page] = created;
    return created;
  }

  /// صفحة السورة خلصت: نقلب على اللي بعدها زي المصحف، وآخر صفحة تعلن الختام.
  void _onPageDone(int page) {
    if (!_isSurahMode || page != _pageNumber) return;
    if (_pageIndex + 1 < _pages.length) {
      _pageController.animateToPage(
        _pageIndex + 1,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOut,
      );
      return;
    }
    setState(() => _surahDone = true);
  }

  /// قلب الصفحة يدويًا: [step] = 1 لللي بعدها، -1 لللي قبلها.
  void _turn(int step) {
    final target = _pageIndex + step;
    if (target < 0 || target >= _pages.length) return;
    _pageController.animateToPage(
      target,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeInOut,
    );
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
    _controllerFor(_pages[index]);
  }

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mushaf = Get.find<MushafController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: const Color(0xFFFEFBF6),
        elevation: 0,
        foregroundColor: Colors.black,
        centerTitle: true,
        title: Text(
          _isSurahMode
              ? 'تسميع سورة ${quran.getSurahNameArabic(widget.surah!)}'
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
            TasmeeSurahChips(tasmee: _tasmee),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (_) => _dragDx = 0,
                onHorizontalDragUpdate: (d) => _dragDx += d.delta.dx,
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  final dx = _dragDx;
                  _dragDx = 0;
                  // سحب لليسار = الصفحة اللي بعدها، ولليمين = اللي قبلها (زي المصحف).
                  if (dx < -80 || v < -300) {
                    _turn(1);
                  } else if (dx > 80 || v > 300) {
                    _turn(-1);
                  }
                },
                child: PageView.builder(
                controller: _pageController,
                // القلب بيتعمل بإيدينا فوق، عشان السحب ما يتاكلش من أي حاجة تانية.
                physics: const NeverScrollableScrollPhysics(),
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
            ),
            Obx(() {
              final dark = mushaf.isDarkMode.value;
              final msg = _tasmee.message.value;
              final hasError = _tasmee.errorPos.value != null;
              final correctWord = _tasmee.correctWordForError;
              final ayahText = _tasmee.ayahTextAtError;
              final heardWord = _tasmee.heard.value;

              return Container(
                color: dark ? const Color(0xFF1A1A1A) : const Color(0xFFFEFBF6),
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
                          '${quran.getSurahNameArabic(widget.surah!)} 🎉',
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
                                  color: dark ? Colors.white : Colors.black87,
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
                            color: dark ? Colors.white70 : Colors.black87,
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
                            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                          ),
                        ] else ...[
                          FilledButton.icon(
                            onPressed: _tasmee.loading.value
                                ? null
                                : (_tasmee.listening.value ? _tasmee.stop : _tasmee.start),
                            icon: Icon(_tasmee.listening.value ? Icons.stop : Icons.mic),
                            label: Text(
                              _tasmee.listening.value ? 'إيقاف الميكروفون' : 'ابدأ التسميع كلمة بكلمة',
                              style: const TextStyle(fontFamily: 'cairo', fontWeight: FontWeight.bold),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: _tasmee.listening.value ? Colors.redAccent : AppColors.primary,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            ),
                          ),
                        ],
                      ],
                    ),
                    TextButton.icon(
                      onPressed: _tasmee.listening.value ? null : _tasmee.selfTest,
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
