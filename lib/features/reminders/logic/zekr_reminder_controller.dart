import 'package:get/get.dart';
import 'package:hive/hive.dart';

import '../../../core/services/notification_service.dart';
import '../models/zekr_reminder_settings.dart';
import 'zekr_widget_bridge.dart';

/// بيمسك إعدادات تذكير الذكر: بيقراها من صندوق الإعدادات، وبيكتبها، وبيجدول
/// الإشعارات من جديد، وبيحدّث الويدجت.
class ZekrReminderController extends GetxController {
  final Box<dynamic> _box = Hive.box('settings');

  final Rx<ZekrReminderSettings> settings = ZekrReminderSettings.defaults().obs;

  @override
  void onInit() {
    super.onInit();
    settings.value = ZekrReminderSettings.fromLookup(_box.get);
    _syncWidget();
  }

  Future<void> toggleEnabled(bool value) async {
    settings.value = settings.value.copyWith(enabled: value);
    if (value && Get.isRegistered<NotificationService>()) {
      await Get.find<NotificationService>().requestFullPermissions();
    }
    await _persist();
  }

  Future<void> setTimesPerDay(int times) async {
    settings.value = settings.value.copyWith(
      timesPerDay: times.clamp(
        ZekrReminderSettings.minTimesPerDay,
        ZekrReminderSettings.maxTimesPerDay,
      ),
    );
    await _persist();
  }

  /// بيظبط الفترة. لو النهاية بقت قبل البداية بنسيب ساعة على الأقل عشان
  /// المرات تلاقي مكان تتوزع فيه.
  Future<void> setWindow({int? startMinutes, int? endMinutes}) async {
    const lastMinute = 24 * 60 - 1;
    var start = startMinutes ?? settings.value.startMinutes;
    var end = endMinutes ?? settings.value.endMinutes;

    if (end <= start) {
      if (startMinutes != null) {
        end = (start + 60).clamp(0, lastMinute);
        start = start.clamp(0, end - 1);
      } else {
        start = (end - 60).clamp(0, lastMinute);
        end = end.clamp(start + 1, lastMinute);
      }
    }

    settings.value =
        settings.value.copyWith(startMinutes: start, endMinutes: end);
    await _persist();
  }

  Future<void> setReciter(ZekrReciter reciter) async {
    settings.value = settings.value.copyWith(reciter: reciter);
    await _persist();
  }

  /// لازم يفضل ذكر واحد على الأقل شغال.
  Future<void> toggleItem(ZekrItem item, bool value) async {
    final items = <ZekrItem>[...settings.value.items];
    if (value) {
      if (!items.contains(item)) items.add(item);
    } else {
      if (items.length <= 1) return;
      items.remove(item);
    }
    items.sort((a, b) => a.index.compareTo(b.index));
    settings.value = settings.value.copyWith(items: items);
    await _persist();
  }

  /// إشعار واحد دلوقتي بنفس الصوت والذكر، للتجربة.
  Future<void> previewNow() async {
    if (!Get.isRegistered<NotificationService>()) return;
    await Get.find<NotificationService>().showZekrReminderNow(settings.value);
  }

  Future<void> _persist() async {
    final current = settings.value;
    for (final entry in current.toMap().entries) {
      await _box.put(entry.key, entry.value);
    }

    if (Get.isRegistered<NotificationService>()) {
      final notificationService = Get.find<NotificationService>();
      if (current.enabled) {
        await notificationService.updateZekrReminders(current);
      } else {
        await notificationService.cancelZekrReminders();
      }
    }

    await _syncWidget();
  }

  Future<void> _syncWidget() async {
    try {
      await ZekrWidgetBridge.sync(settings.value);
    } catch (error) {
      // الويدجت مش أساسية للتذكير، فمش بنوقف الحفظ بسببها.
      // ignore: avoid_print
      print('ZekrReminderController: تعذّر تحديث الويدجت - $error');
    }
  }
}
