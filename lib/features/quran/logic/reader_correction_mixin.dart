import 'package:flutter/widgets.dart';

import 'tasmee_controller.dart';
import 'tasmee_dependencies.dart';

/// وضع «قراءة مع التصحيح» لأي صفحة مصحف: نفس محرك التسميع، بس النص كله
/// مكتوب وثابت (revealAll)، والمؤشر بيتحرك عليه أخضر، والغلط بيحمّر — ومن
/// غير أي صوت قارئ (silent)، لأن الصوت مكانه صفحة التسميع.
///
/// الشاشتين اللي بيعرضوا صفحة مصحف (المصحف وصفحة القرآن) بيشاركوا الكود ده
/// عشان زرار المايك في الاتنين يتصرّف بنفس الطريقة.
mixin ReaderCorrectionMixin<T extends StatefulWidget> on State<T> {
  TasmeeController? readerTasmee;

  /// رقم صفحة المصحف اللي الكنترولر متعمل عليها.
  int? readerPage;

  /// الوضع مطلوب حتى لو الكنترولر لسه بيتجهّز أو بيتنقل لصفحة تانية.
  bool readerWanted = false;
  bool _readerBusy = false;

  bool get readerOn => readerTasmee != null;

  /// زرار المايك: بيشغّل الوضع على الصفحة دي، وبإيده بيقفله.
  Future<void> toggleReader(int pageNumber) async {
    if (readerWanted) {
      await exitReader();
      return;
    }
    if (pageNumber < 1) return;
    setState(() => readerWanted = true);
    await _startReader(pageNumber);
  }

  Future<void> exitReader() async {
    if (mounted) setState(() => readerWanted = false);
    await stopReader();
  }

  Future<void> _startReader(int pageNumber) async {
    if (_readerBusy) return;
    _readerBusy = true;
    try {
      ensureTasmeeDependencies();
      // مش silent: عايزين التصحيح الصوتي يشتغل — الكلمة الصح بس، من غير
      // الآية. `silent` كان بيمنع كل الصوت فمفيش "اسمعها صح".
      final created =
          TasmeeController(pageNumber, revealAll: true, silent: false);
      if (!mounted || !readerWanted) return;
      setState(() {
        readerTasmee = created;
        readerPage = pageNumber;
      });
      await created.load();
      if (!mounted || !readerWanted || readerTasmee != created) return;
      if (!created.ready) {
        // الصفحة اتجهّزت ناقصة: نقول للمستخدم ليه، بدل شريط ساكت.
        if (created.message.value.isEmpty) {
          created.message.value =
              'تعذّر تجهيز الصفحة لوضع القراءة — جرّب صفحة تانية';
        }
        return;
      }
      await created.start();
    } catch (e) {
      // أي خطأ في التجهيز أو التشغيل يبان في الشريط، ما يموتش في السكات.
      final shown = readerTasmee;
      if (shown != null && shown.message.value.isEmpty) {
        shown.message.value = 'تعذّر تشغيل وضع القراءة — اقفل وافتح تاني';
      }
      debugPrint('[reader] start failed: $e');
    } finally {
      _readerBusy = false;
    }
  }

  Future<void> stopReader() async {
    final current = readerTasmee;
    if (current == null) return;
    if (mounted) {
      setState(() {
        readerTasmee = null;
        readerPage = null;
      });
    } else {
      readerTasmee = null;
      readerPage = null;
    }
    current.stop();
    current.dispose();
  }

  /// قلب الصفحة في وضع القراءة: المراجعة بتتنقل للصفحة الجديدة.
  void onReaderPageChanged(int pageNumber) {
    if (!readerWanted) return;
    if (pageNumber < 1) {
      exitReader();
      return;
    }
    if (pageNumber == readerPage) return;
    stopReader().whenComplete(() {
      // بنستنى الجلسة اللي فاتت تسيب المايك قبل ما نفتح واحدة جديدة.
      Future.delayed(const Duration(milliseconds: 800), () {
        if (!mounted || !readerWanted || readerTasmee != null) return;
        _startReader(pageNumber);
      });
    });
  }

  /// لازم تتنادى من dispose بتاع الشاشة.
  void disposeReader() {
    readerWanted = false;
    final current = readerTasmee;
    readerTasmee = null;
    readerPage = null;
    if (current != null) {
      current.stop();
      current.dispose();
    }
  }
}
