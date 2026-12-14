import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../data/khatmah_model.dart';
import 'package:uuid/uuid.dart';

class KhatmahController extends GetxController {
  var khatmat = <KhatmahModel>[].obs;
  late Box _khatmahBox;

  @override
  void onInit() async {
    super.onInit();
    _khatmahBox = await Hive.openBox('khatmah_box');
    _loadKhatmat();
  }

  void _loadKhatmat() {
    final data = _khatmahBox.get('khatmat_list', defaultValue: []);
    if (data is List) {
      final List<KhatmahModel> list = data.map((e) {
        return KhatmahModel.fromMap(Map<String, dynamic>.from(e as Map));
      }).toList();
      khatmat.assignAll(list);
    }
  }

  void addKhatmah(String title, int days, {int startPage = 1}) {
    final newKhatmah = KhatmahModel(
      id: const Uuid().v4(),
      title: title,
      startDate: DateTime.now(),
      durationDays: days,
      initialPage: startPage,
      lastReadPage: startPage > 1 ? startPage - 1 : 0,
      readPages: [],
    );
    khatmat.add(newKhatmah);
    _saveToHive();
  }

  /// بيسجّل صفحة كـ مقروءة، وبيرجّع true لو حصل تغيير فعلي.
  ///
  /// آخر صفحة بتتقدم للأمام بس: القارئ اللي بيرجع يصحح صفحة قديمة ما بيرجّعش
  /// ورد الختمة لورا. لكن حتى لو الصفحة متسجلة قبل كده، `lastReadPage` لازم
  /// يوصل لها — قبل كده كان بيتحرك جوه شرط «الصفحة مش متسجلة»، فلو الصفحة
  /// اتسجلت في وقت تاني (بالسحب أو بالزر) مكان الوقوف كان بيفضل قديم،
  /// والورد يبان كأنه ما اتسجلش.
  bool updateProgress(String id, int page) {
    final index = khatmat.indexWhere((element) => element.id == id);
    if (index == -1) return false;
    final khatmah = khatmat[index];
    final int target = page.clamp(1, 604);
    // بعد ما ورد النهاردة يتسجل، مفيش تسجيل صفحات بعد نهايته: الورد بيوقّفه
    // النهاردة ويفتح له ورد جديد بكرة.
    if (khatmah.wardRecordedToday &&
        khatmah.todayWardEnd != null &&
        target > khatmah.todayWardEnd!) {
      return false;
    }
    var changed = false;
    if (!khatmah.readPages.contains(target)) {
      khatmah.readPages.add(target);
      changed = true;
    }
    if (target > khatmah.lastReadPage) {
      khatmah.lastReadPage = target;
      changed = true;
    }
    if (changed) {
      khatmat.refresh();
      _saveToHive();
    }
    return changed;
  }


  /// «أتممت الورد»: الورد علامة على إنه خلّص حصته النهاردة — مش بوابة.
  ///
  /// - أول ضغطة في اليوم: بتسجل الصفحات لحد هدف اليوم، وبتجمّد حدود الورد
  ///   (`todayWardStart`/`todayWardEnd`) عشان تفضل «٢٢ → ٤١» طول اليوم.
  /// - أي ضغطة بعد كده: بتسجل أي صفحات جديدة وصلها وبس، من غير ما تفتح ورد
  ///   يوم تاني ومن غير ما ترفض («نكمل بكرة» اتشالت).
  ///
  /// الختمة الشغالة: أول ختمة لسه ما خلصتش.
  KhatmahModel? get activeKhatmah {
    for (final k in khatmat) {
      if (!k.isComplete) return k;
    }
    return null;
  }

  /// بيرجع [WardOutcome]، أو null لو الختمة مش موجودة.
  WardOutcome? finishTodayPortion(String id) {
    final index = khatmat.indexWhere((element) => element.id == id);
    if (index == -1) return null;
    final khatmah = khatmat[index];

    final String today = KhatmahModel.todayKey();
    final bool firstToday = khatmah.lastPortionDate != today;

    // هدف اليوم = أول نهاية ورد بعد آخر صفحة وقف عندها.
    final int currentTarget = khatmah.targetPageForToday.clamp(1, 604);
    final int startPage = (khatmah.lastReadPage > 0
            ? khatmah.lastReadPage + 1
            : khatmah.initialPage)
        .clamp(1, 604);

    // بعد ما ورد النهاردة يتسجل، الضغط تاني بيسدّ أي صفحات ناقصة لحد نهاية
    // ورد النهاردة وبس — مش بيقفز لورد بكرة.
    final int end = firstToday
        ? currentTarget
        : (khatmah.todayWardEnd ?? khatmah.lastReadPage).clamp(1, 604);

    final List<int> newlyRead = [];
    for (int i = startPage; i <= end; i++) {
      if (!khatmah.readPages.contains(i)) {
        khatmah.readPages.add(i);
        newlyRead.add(i);
      }
    }

    if (firstToday) {
      // حدود النهاردة بتتجمّد من أول ضغطة، حتى لو ما كانش فيه صفحات جديدة.
      khatmah.todayWardStart = startPage;
      khatmah.todayWardEnd = currentTarget;
      khatmah.lastPortionDate = today;
    }

    if (newlyRead.isNotEmpty) {
      _lastAddedPages[id] = newlyRead;
      _lastPageBeforeFinish[id] = khatmah.lastReadPage;
      if (end > khatmah.lastReadPage) {
        khatmah.lastReadPage = end;
      }
    }

    khatmat.refresh();
    _saveToHive();

    return WardOutcome(
      status: newlyRead.isEmpty
          ? WardStatus.nothingNew
          : (firstToday ? WardStatus.firstToday : WardStatus.extraPages),
      pages: newlyRead.length,
      start: startPage,
      end: end,
    );
  }

  final Map<String, List<int>> _lastAddedPages = {};
  final Map<String, int> _lastPageBeforeFinish = {};

  void undoLastPortion(String id) {
    final index = khatmat.indexWhere((element) => element.id == id);
    if (index != -1 && _lastAddedPages.containsKey(id)) {
      final khatmah = khatmat[index];
      for (var page in _lastAddedPages[id]!) {
        khatmah.readPages.remove(page);
      }
      khatmah.lastReadPage = _lastPageBeforeFinish[id] ?? 0;
      // التراجع بيرجّع الورد كمان، فالحق يتسجل تاني.
      khatmah.lastPortionDate = null;
      khatmah.todayWardStart = null;
      khatmah.todayWardEnd = null;
      
      _lastAddedPages.remove(id);
      _lastPageBeforeFinish.remove(id);

      khatmat.refresh();
      _saveToHive();
    }
  }

  void deleteKhatmah(String id) {
    khatmat.removeWhere((element) => element.id == id);
    _saveToHive();
  }

  /// الحفظ بيفتح الصندوق لو لسه ما اتفتحش. قبل كده كان بيكتب على
  /// `_khatmahBox` اللي بيتظبط في onInit (اللي بيستنى openBox)، فلو المستخدم
  /// أنشأ ختمة قبل ما onInit يخلص الحفظ كان بيرمي LateInitializationError
  /// والختمة ما كانتش بتتسجل خالص.
  Future<void> _saveToHive() async {
    final box = Hive.isBoxOpen('khatmah_box')
        ? Hive.box('khatmah_box')
        : await Hive.openBox('khatmah_box');
    await box.put('khatmat_list', khatmat.map((e) => e.toMap()).toList());
  }

  void completeKhatmah(String id) {
    final index = khatmat.indexWhere((element) => element.id == id);
    if (index != -1) {
      deleteKhatmah(id);
      final box = Hive.box('settings');
      int totalCompleted = box.get('total_completed_khatmat', defaultValue: 0);
      box.put('total_completed_khatmat', totalCompleted + 1);
    }
  }
}

/// إيه اللي حصل لما اتضغط «أتممت الورد».
enum WardStatus {
  /// أول ورد النهاردة: اتسجلت حصة اليوم وحدودها اتجمّدت.
  firstToday,

  /// الورد متسجل خلاص: اللي اتسجل دلوقتي صفحات زيادة وصلها بعد حصته.
  extraPages,

  /// مفيش حاجة جديدة: كل اللي وصلها متسجل.
  nothingNew,
}

class WardOutcome {
  final WardStatus status;

  /// عدد الصفحات اللي اتسجلت في الضغطة دي.
  final int pages;

  /// حدود ورد النهاردة (من/إلى) بعد الضغطة.
  final int start;
  final int end;

  const WardOutcome({
    required this.status,
    required this.pages,
    required this.start,
    required this.end,
  });
}
