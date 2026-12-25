import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../data/khatmah_model.dart';
import 'package:uuid/uuid.dart';

class KhatmahController extends GetxController {
  var khatmat = <KhatmahModel>[].obs;
  late Box _khatmahBox;
  late Box _settingsBox;

  /// عدّادين تراكميين ما بينقصوش لما ختمة تتشال أو تخلص — عشان شاشة
  /// الإحصائيات ما تقلّش أرقامها فجأة.
  static const String pagesTotalKey = 'total_pages_read';
  static const String wardsTotalKey = 'total_wards_completed';

  @override
  void onInit() async {
    super.onInit();
    _khatmahBox = await Hive.openBox('khatmah_box');
    // العدّادات التراكمية بتتحفظ في settings؛ بنفتحه هنا عشان ما نعتمدش على
    // ترتيب التهيئة في main.
    _settingsBox = await Hive.openBox('settings');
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
    _ensureCountersBaseline();
  }

  /// أول مرة: العدّادات بتبدأ من اللي متسجل فعلاً في الختمات الموجودة.
  void _ensureCountersBaseline() {
    final box = _settingsBox;
    if (box.get(pagesTotalKey) == null) {
      // الختمات اللي خلصت قبل التحديث صفحاتها مش موجودة في أي مكان، وكل
      // واحدة منها كانت قراءة مصحف كامل، فبنحسبها ٦٠٤ صفحة.
      final int completedBefore =
          box.get('total_completed_khatmat', defaultValue: 0) as int? ?? 0;
      final int pages = khatmat.fold<int>(0, (sum, k) => sum + k.pagesRecorded) +
          604 * completedBefore;
      box.put(pagesTotalKey, pages);
    }
    if (box.get(wardsTotalKey) == null) {
      final int wards =
          khatmat.fold<int>(0, (sum, k) => sum + k.wardsCompleted);
      box.put(wardsTotalKey, wards);
    }
  }

  /// مفتاح الصفحات اللي اتقرأت برّه الختمة في اليوم الحالي.
  static const String freeReadingDayKey = 'free_read_pages_day';

  /// صفحة اتقرأت برّه الختمة (فهرس السور، الأجزاء، آخر قراءة): بتتسجل في
  /// عدّاد «صفحات مقروءة» التراكمي، وكل صفحة بتتحسب مرة واحدة في اليوم —
  /// فالتقليب ورا وقدّام ما بيضخّمش الرقم، وقراءة نفس السورة يوم تاني بتتحسب.
  ///
  /// الختمة نفسها ما بتتلمسش: لا `readPages` ولا `lastReadPage` ولا ورد
  /// النهاردة.
  bool noteFreeReadingPage(int page) {
    if (!Hive.isBoxOpen('settings')) return false;
    final box = Hive.box('settings');
    final int target = page.clamp(1, 604);
    final String today = KhatmahModel.todayKey();

    String day = '';
    final List<int> pages = <int>[];
    final raw = box.get(freeReadingDayKey);
    if (raw is Map) {
      day = (raw['day'] ?? '').toString();
      final saved = raw['pages'];
      if (saved is List) {
        for (final p in saved) {
          if (p is num) pages.add(p.toInt());
        }
      }
    }

    final bool sameDay = day == today;
    if (sameDay && pages.contains(target)) return false;
    final List<int> updated = sameDay ? pages : <int>[];
    updated.add(target);
    box.put(freeReadingDayKey, {'day': today, 'pages': updated});

    final int current = box.get(pagesTotalKey, defaultValue: 0) as int;
    box.put(pagesTotalKey, (current + 1).clamp(0, 1 << 30));
    return true;
  }

  void _bumpCounters({int pages = 0, int wards = 0}) {
    final box = _settingsBox;
    if (pages != 0) {
      final int current = (box.get(pagesTotalKey, defaultValue: 0) as int);
      box.put(pagesTotalKey, (current + pages).clamp(0, 1 << 30));
    }
    if (wards != 0) {
      final int current = (box.get(wardsTotalKey, defaultValue: 0) as int);
      box.put(wardsTotalKey, (current + wards).clamp(0, 1 << 30));
    }
  }

  void addKhatmah(String title, int days,
      {int startPage = 1, String wardUnit = 'juz'}) {
    final newKhatmah = KhatmahModel(
      id: const Uuid().v4(),
      title: title,
      startDate: DateTime.now(),
      durationDays: days,
      initialPage: startPage,
      lastReadPage: startPage > 1 ? startPage - 1 : 0,
      wardUnit: wardUnit,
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
      _bumpCounters(pages: 1);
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


  /// بيسجّل آخر صفحة وقف عليها القارئ — موقع بس، مش إنجاز. الصفحة ما بتتحسبش
  /// مقروءة غير لما يدوس «أتممت الورد» أو «أتممت القراءة».
  void noteReadingPosition(String id, int page) {
    final index = khatmat.indexWhere((element) => element.id == id);
    if (index == -1) return;
    final khatmah = khatmat[index];
    final int target = page.clamp(1, 604);
    if (khatmah.lastSeenPage == target) return;
    khatmah.lastSeenPage = target;
    _saveToHive();
  }

  /// الختمة الشغالة: أول ختمة لسه ما خلصتش.
  KhatmahModel? get activeKhatmah {
    for (final k in khatmat) {
      if (!k.isComplete) return k;
    }
    return null;
  }

  /// «أتممت الورد»: بيعمل الشغلتين مع بعض.
  ///
  /// ١) بيسجّل الورد المفتوح دلوقتي بالكامل (من `todayWardStart` لـ
  ///    `todayWardEnd`، أو هدف اليوم لو دي أول ضغطة النهاردة).
  /// ٢) بيفتح الورد اللي بعده على طول في نفس اليوم — بنفس عدد صفحات الورد —
  ///    فالمصحف يكمل لحد نهايته، ويتكرر عادي (وردين وتلاتة في يوم).
  ///
  /// بيرجع [WardOutcome]، أو null لو الختمة مش موجودة أو خلصت.
  WardOutcome? finishTodayPortion(String id) {
    final index = khatmat.indexWhere((element) => element.id == id);
    if (index == -1) return null;
    final khatmah = khatmat[index];
    if (khatmah.isComplete) return null;

    final String today = KhatmahModel.todayKey();
    final bool firstToday = khatmah.lastPortionDate != today;
    final List<(int, int)> ranges = khatmah.wardRanges;
    // رقم الورد اللي بيتسجل دلوقتي: لو النهاردة فيه ورد مفتوح متسجل، هو
    // اللي بيتسجل؛ وإلا يبقى الورد الحالي.
    int wardIndex = khatmah.currentWardIndex;
    if (!firstToday && khatmah.todayWardStart != null) {
      final int found =
          ranges.indexWhere((r) => r.$1 == khatmah.todayWardStart);
      if (found != -1) wardIndex = found;
    }
    final (int wardStartRange, int wardEndRange) = ranges.isEmpty
        ? khatmah.currentWard
        : ranges[wardIndex.clamp(0, ranges.length - 1)];

    // الورد المفتوح دلوقتي.
    final int wardStart = firstToday
        ? wardStartRange.clamp(1, 604)
        : (khatmah.todayWardStart ?? wardStartRange).clamp(1, 604);
    final int wardEnd = firstToday
        ? wardEndRange.clamp(1, 604)
        : (khatmah.todayWardEnd ?? wardEndRange).clamp(1, 604);

    // ١) تسجيل الورد الحالي كامل.
    final List<int> newlyRead = [];
    for (int i = wardStart; i <= wardEnd; i++) {
      if (!khatmah.readPages.contains(i)) {
        khatmah.readPages.add(i);
        newlyRead.add(i);
      }
    }
    _lastAddedPages[id] = newlyRead;
    _bumpCounters(pages: newlyRead.length, wards: 1);
    _lastPageBeforeFinish[id] = khatmah.lastReadPage;
    _lastWindow[id] = <int>[
      khatmah.todayWardStart ?? 0,
      khatmah.todayWardEnd ?? 0,
      khatmah.lastPortionDate == null ? 0 : 1,
    ];
    if (wardEnd > khatmah.lastReadPage) khatmah.lastReadPage = wardEnd;

    // ٢) فتح الورد اللي بعده على طول (نفس اليوم) — حدود الورد الجاي من
    // نفس خطة الأوراد (جزء/حزب/صفحات).
    final int nextStart =
        (wardIndex + 1 < ranges.length ? ranges[wardIndex + 1].$1 : 604)
            .clamp(1, 604);
    final int nextEnd =
        (wardIndex + 1 < ranges.length ? ranges[wardIndex + 1].$2 : 604)
            .clamp(1, 604);
    khatmah.todayWardStart = nextStart;
    khatmah.todayWardEnd = nextEnd;
    khatmah.lastPortionDate = today;

    khatmat.refresh();
    _saveToHive();

    return WardOutcome(
      status: firstToday ? WardStatus.firstToday : WardStatus.extraPages,
      pages: newlyRead.length,
      start: wardStart,
      end: wardEnd,
      nextStart: nextStart,
      nextEnd: nextEnd,
    );
  }

  final Map<String, List<int>> _lastAddedPages = {};
  final Map<String, int> _lastPageBeforeFinish = {};
  /// حدود الورد وعلامة اليوم قبل آخر ضغطة، عشان «تراجع» يرجّعها.
  final Map<String, List<int>> _lastWindow = {};

  void undoLastPortion(String id) {
    final index = khatmat.indexWhere((element) => element.id == id);
    if (index != -1 && _lastAddedPages.containsKey(id)) {
      final khatmah = khatmat[index];
      for (var page in _lastAddedPages[id]!) {
        khatmah.readPages.remove(page);
      }
      // التراجع بيرجّع العدّادات كمان، عشان ما تفضلش محسوبة مرتين.
      _bumpCounters(pages: -_lastAddedPages[id]!.length, wards: -1);
      _lastAddedPages.remove(id);
      khatmah.lastReadPage = _lastPageBeforeFinish[id] ?? 0;
      // التراجع بيرجّع الورد كمان، فالحق يتسجل تاني.
      final prev = _lastWindow[id];
      if (prev != null && prev[2] == 1) {
        // كان فيه ورد متسجل النهاردة قبل الضغطة: نرجّعه زي ما كان.
        khatmah.lastPortionDate = KhatmahModel.todayKey();
        khatmah.todayWardStart = prev[0] == 0 ? null : prev[0];
        khatmah.todayWardEnd = prev[1] == 0 ? null : prev[1];
      } else {
        khatmah.lastPortionDate = null;
        khatmah.todayWardStart = null;
        khatmah.todayWardEnd = null;
      }
      _lastWindow.remove(id);
      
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

  /// الورد اللي اتسجل في الضغطة دي (من/إلى).
  final int start;
  final int end;

  /// الورد الجديد اللي اتفتح بعدها.
  final int nextStart;
  final int nextEnd;

  const WardOutcome({
    required this.status,
    required this.pages,
    required this.start,
    required this.end,
    required this.nextStart,
    required this.nextEnd,
  });
}
