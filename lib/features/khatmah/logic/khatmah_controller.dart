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

  /// «أتممت الورد»: بيسجّل ورد النهاردة في الختمة (وبيتحسب في الإحصائيات،
  /// لأنها بتقرا `readPages` من نفس الصندوق).
  ///
  /// بيرجع true لو الورد اتسجل، وfalse لو كان متسجل خلاص النهاردة.
  ///
  /// قبل كده كانت بوابة `isEndOfPortion(lastReadPage)` بتمنع أي تسجيل تاني
  /// بعد أول ورد، لأن `lastReadPage` بيفضل واقف على نهاية ورد، فالزرار كان
  /// بيشتغل مرة واحدة بس. دلوقتي البوابة بالتاريخ: ورد واحد في اليوم.
  bool finishTodayPortion(String id) {
    final index = khatmat.indexWhere((element) => element.id == id);
    if (index == -1) return false;
    final khatmah = khatmat[index];

    final String today = KhatmahModel.todayKey();
    if (khatmah.lastPortionDate == today) return false;

    // جلب صفحة الهدف بناءً على منطق الحساب الموحد
    final int currentTarget = khatmah.targetPageForToday;
    final int startPage =
        (khatmah.lastReadPage > 0 ? khatmah.lastReadPage + 1 : khatmah.initialPage);

    final List<int> newlyRead = [];
    for (int i = startPage; i <= currentTarget; i++) {
      if (!khatmah.readPages.contains(i)) {
        khatmah.readPages.add(i);
        newlyRead.add(i);
      }
    }

    if (newlyRead.isEmpty) return false;

    _lastAddedPages[id] = newlyRead;
    _lastPageBeforeFinish[id] = khatmah.lastReadPage;
    khatmah.lastReadPage = currentTarget;
    khatmah.lastPortionDate = today;
    khatmat.refresh();
    _saveToHive();
    return true;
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
