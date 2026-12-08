import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/zekr_reminder_settings.dart';
import 'zekr_schedule.dart';

/// الوصلة مع ويدجت الشاشة الرئيسية على أندرويد.
///
/// الويدجت نفسها Kotlin (`ZekrWidgetProvider`) وبتقرا الإعدادات من
/// SharedPreferences، والوصلة دي هي اللي بتكتبها. أي فشل هنا مش بيوقف
/// التذكير نفسه، عشان كده كل الأخطاء بتتسجل وبتتبلع.
class ZekrWidgetBridge {
  ZekrWidgetBridge._();

  static const MethodChannel _channel = MethodChannel('ghiras/zekr_widget');

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  static Future<void> sync(ZekrReminderSettings settings) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('update', <String, Object?>{
        'enabled': settings.enabled,
        'items': buildZekrSlots(settings)
            .map((slot) => slot.item.widgetText)
            .toSet()
            .toList(),
        'startMinutes': settings.startMinutes,
        'endMinutes': settings.endMinutes,
        'timesPerDay': settings.timesPerDay,
        'times': buildZekrSlots(settings)
            .map((slot) => slot.minuteOfDay)
            .toList(),
      });
    } on MissingPluginException {
      debugPrint('ZekrWidgetBridge: مفيش ويدجت على المنصة دي');
    } on PlatformException catch (error) {
      debugPrint('ZekrWidgetBridge: فشل تحديث الويدجت - ${error.message}');
    }
  }
}
