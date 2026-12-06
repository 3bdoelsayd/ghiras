import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:quran/quran.dart' as quran;
import 'logic/mushaf_controller.dart';
import 'logic/tasmee_controller.dart';
import 'widgets/quran_page_widget.dart';
import '../../core/constants/app_colors.dart';

/// شاشة التسميع: تعرض الآيات وأرقامها، وتكشف الكلمات فور نطقها كلمة بكلمة.
class TasmeeScreen extends StatefulWidget {
  final int pageNumber;
  const TasmeeScreen({super.key, required this.pageNumber});

  @override
  State<TasmeeScreen> createState() => _TasmeeScreenState();
}

class _TasmeeScreenState extends State<TasmeeScreen> {
  late final TasmeeController _tasmee;

  @override
  void initState() {
    super.initState();
    _tasmee = TasmeeController(widget.pageNumber)..load();
  }

  @override
  void dispose() {
    _tasmee.dispose();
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
          'تسميع - صفحة ${widget.pageNumber}',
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
            Obx(() {
              final entries = _tasmee.surahsOnPage;
              if (entries.isEmpty) return const SizedBox.shrink();
              final playing = _tasmee.playingSurah.value;
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final e in entries)
                      ActionChip(
                        avatar: Icon(
                          playing == e.surah
                              ? Icons.stop_circle_outlined
                              : Icons.play_circle_fill,
                          size: 18,
                          color: AppColors.primary,
                        ),
                        label: Text(
                          quran.getSurahNameArabic(e.surah),
                          style: const TextStyle(
                            fontFamily: 'cairo',
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        backgroundColor: playing == e.surah
                            ? AppColors.primary.withOpacity(0.15)
                            : null,
                        onPressed: () => _tasmee.toggleSurahAudio(e.surah),
                      ),
                  ],
                ),
              );
            }),
            Expanded(
              child: QuranPageWidget(pageNumber: widget.pageNumber, tasmee: _tasmee),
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
