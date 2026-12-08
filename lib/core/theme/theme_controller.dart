import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../constants/app_colors.dart';
import '../../features/quran/logic/mushaf_controller.dart';

/// بيتحكم في وضع العرض (فاتح / داكن / حسب النظام) ويحفظه في الإعدادات.
class ThemeController extends GetxController {
  static const String settingsBox = 'settings';
  static const String storageKey = 'themeMode';

  final Rx<ThemeMode> mode = ThemeMode.light.obs;

  bool get isDarkMode => mode.value == ThemeMode.dark;

  @override
  void onInit() {
    super.onInit();
    mode.value = _readStored();
    final bool dark = _isDarkNow(mode.value);
    AppColors.setDark(dark);
    applySystemChrome(dark);
  }

  ThemeMode _readStored() {
    try {
      final stored = Hive.box(settingsBox).get(storageKey);
      switch (stored) {
        case 'dark':
          return ThemeMode.dark;
        case 'system':
          return ThemeMode.system;
        default:
          return ThemeMode.light;
      }
    } catch (_) {
      return ThemeMode.light;
    }
  }

  bool _isDarkNow(ThemeMode value) {
    if (value == ThemeMode.system) {
      return WidgetsBinding.instance.platformDispatcher.platformBrightness ==
          Brightness.dark;
    }
    return value == ThemeMode.dark;
  }

  void setMode(ThemeMode value) {
    mode.value = value;
    try {
      Hive.box(settingsBox).put(storageKey, _nameOf(value));
    } catch (_) {}
    final bool dark = _isDarkNow(value);
    AppColors.setDark(dark);
    _syncReader(dark);
    applySystemChrome(dark);
  }

  void toggleDark() => setMode(isDarkMode ? ThemeMode.light : ThemeMode.dark);

  /// بيتنده من جذر التطبيق بعد ما فلاتر تحدد الثيم الفعلي،
  /// فبيخلي ألوان [AppColors] متطابقة مع اللي على الشاشة.
  void syncWithBrightness(Brightness brightness) {
    final bool dark = brightness == Brightness.dark;
    if (AppColors.isDark == dark) return;
    AppColors.setDark(dark);
    applySystemChrome(dark);
  }

  /// شريط الحالة والنافيجيشن ياخدوا ألوان الوضع الحالي.
  void applySystemChrome(bool dark) {
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          dark ? Brightness.light : Brightness.dark,
    ));
  }

  /// صفحة المصحف بتفتح على نفس وضع التطبيق لما الوضع يتغير من الإعدادات.
  void _syncReader(bool dark) {
    if (Get.isRegistered<MushafController>()) {
      final mushaf = Get.find<MushafController>();
      if (mushaf.isDarkMode.value != dark) {
        mushaf.isDarkMode.value = dark;
      }
    }
  }

  String _nameOf(ThemeMode value) {
    switch (value) {
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
      case ThemeMode.light:
        return 'light';
    }
  }
}
