import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'logic/mushaf_controller.dart';
import 'logic/quran_audio_controller.dart';
import 'logic/tasmee_controller.dart';
import 'widgets/quran_page_widget.dart';
import '../../core/constants/app_colors.dart';

/// شاشة التسميع: نفس صفحة المصحف بالظبط، لكن الكلمات مخفية لحد ما القارئ يقرأها.
/// أول غلطة بتقف المايك وتعلّم الكلمة بالأحمر وتشغّل الآية بصوت القارئ المختار.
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
    if (!Get.isRegistered<QuranAudioController>()) {
      Get.put(QuranAudioController());
    }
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
            tooltip: 'إعادة',
            icon: const Icon(Icons.refresh),
            onPressed: _tasmee.reset,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: QuranPageWidget(pageNumber: widget.pageNumber, tasmee: _tasmee),
            ),
            Obx(() {
              final dark = mushaf.isDarkMode.value;
              final msg = _tasmee.message.value;
              return Container(
                color: dark ? const Color(0xFF1A1A1A) : const Color(0xFFFEFBF6),
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (msg.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          msg,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'cairo',
                            fontSize: 13,
                            color: _tasmee.errorPos.value != null
                                ? const Color(0xFFE53935)
                                : (dark ? Colors.white70 : Colors.black87),
                          ),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: _tasmee.loading.value
                              ? null
                              : (_tasmee.listening.value ? _tasmee.stop : _tasmee.start),
                          icon: Icon(_tasmee.listening.value ? Icons.stop : Icons.mic),
                          label: Text(
                            _tasmee.listening.value ? 'إيقاف' : 'ابدأ التسميع',
                            style: const TextStyle(fontFamily: 'cairo'),
                          ),
                          style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                        ),
                        if (_tasmee.errorPos.value != null) ...[
                          const SizedBox(width: 12),
                          OutlinedButton(
                            onPressed: () {
                              final pos = _tasmee.errorPos.value!;
                              final w = _tasmee.words.firstWhere((x) => x.matchIndex == pos);
                              _tasmee.playCorrection(w.surah, w.ayah);
                            },
                            child: const Text('اسمع التصحيح', style: TextStyle(fontFamily: 'cairo')),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
