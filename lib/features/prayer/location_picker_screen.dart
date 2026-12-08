import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/location_service.dart';
import '../../core/services/prayer_service.dart';
import '../settings/settings_screen.dart';

class LocationPickerController extends GetxController {
  final _box = Hive.box('settings');

  var isSearching = false.obs;
  var searchError = ''.obs;
  var isGpsLoading = false.obs;
  var currentCity = ''.obs;
  var suggestions = <GeoPlace>[].obs;

  /// آخر حالة فشل من الـ GPS، عشان نعرض الزرار الصح (إعدادات التطبيق أو
  /// إعدادات الموقع في النظام).
  var gpsStatus = Rxn<LocationStatus>();

  Timer? _debounce;

  @override
  void onInit() {
    super.onInit();
    final saved = _box.get('manualCity', defaultValue: '') as String? ?? '';
    final last = _box.get('lastCity', defaultValue: '') as String? ?? '';
    currentCity.value = saved.isNotEmpty ? saved : last;
  }

  @override
  void onClose() {
    _debounce?.cancel();
    super.onClose();
  }

  /// المستخدم بيكتب: بنستنى نص ثانية بعد آخر حرف وبعدين نسأل.
  void onQueryChanged(String value) {
    _debounce?.cancel();
    searchError.value = '';
    final query = value.trim();
    if (query.length < 2) {
      suggestions.clear();
      isSearching.value = false;
      return;
    }
    isSearching.value = true;
    _debounce = Timer(const Duration(milliseconds: 450), () => _runSearch(query));
  }

  Future<void> _runSearch(String query) async {
    final results = await LocationService.searchCities(query);
    if (isClosed) return;
    suggestions.assignAll(results);
    isSearching.value = false;
    if (results.isEmpty) {
      searchError.value = 'مفيش نتائج بالاسم ده، جرّب اسم تاني';
    }
  }

  Future<void> selectPlace(GeoPlace place) async {
    suggestions.clear();
    await _apply(place, manual: true);
  }

  Future<void> useGps() async {
    isGpsLoading.value = true;
    searchError.value = '';
    gpsStatus.value = null;

    final outcome = await LocationService.locate();
    isGpsLoading.value = false;
    if (isClosed) return;

    if (outcome.ok) {
      await _apply(outcome.place!, manual: false);
      return;
    }

    gpsStatus.value = outcome.status;
    searchError.value = switch (outcome.status) {
      LocationStatus.permissionDenied =>
        'التطبيق مش مسموح له بالوصول للموقع. اسمح له وجرّب تاني.',
      LocationStatus.permissionDeniedForever =>
        'إذن الموقع مرفوض نهائي. افتح إعدادات التطبيق واسمح بالموقع.',
      LocationStatus.servicesOff =>
        'خدمة الموقع (GPS) مقفولة من النظام. فعّلها وجرّب تاني.',
      _ => 'مش قادرين نحدد موقعك دلوقتي. جرّب تاني، أو اكتب اسم مدينتك تحت.',
    };
  }

  Future<void> openSystemSettings() async {
    if (gpsStatus.value == LocationStatus.servicesOff) {
      await LocationService.openLocationSettings();
    } else {
      await LocationService.openAppSettings();
    }
  }

  Future<void> _apply(GeoPlace place, {required bool manual}) async {
    _box.put('manualCity', place.label);
    if (manual) {
      _box.put('manualLat', place.lat);
      _box.put('manualLng', place.lng);
      _box.put('useManualLocation', true);
    } else {
      _box.put('useManualLocation', false);
      _box.delete('manualLat');
      _box.delete('manualLng');
      _box.put('lastLat', place.lat);
      _box.put('lastLng', place.lng);
      _box.put('lastCity', place.label);
      _box.put('lastFixedAt', DateTime.now().toIso8601String());
    }
    currentCity.value = place.label;

    try {
      final settingsCtrl = Get.find<SettingsController>();
      settingsCtrl.useManualLocation.value = manual;
      settingsCtrl.isAutomaticLocation.value = !manual;
    } catch (_) {}

    await Get.find<PrayerService>().updateSettings();
    if (isClosed) return;
    Get.back();
    Get.snackbar(
      "✅ تم تحديث الموقع",
      "مواقيت الأذان الآن لـ ${place.label}",
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: manual ? AppColors.primary : Colors.green,
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
    );
  }
}

class LocationPickerScreen extends StatelessWidget {
  const LocationPickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    AppColors.syncOf(context);
    final ctrl = Get.put(LocationPickerController());
    final searchCtrl = TextEditingController();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textDark),
            onPressed: () => Get.back()),
        title: Text("الموقع الجغرافي",
            style: TextStyle(
                fontFamily: 'Cairo',
                fontWeight: FontWeight.w900,
                fontSize: 20,
                color: AppColors.textDark)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(Icons.location_on_rounded, size: 64, color: AppColors.primary),
            const SizedBox(height: 12),
            Text("حدد موقعك للحصول على مواقيت صلاة دقيقة",
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'Cairo', fontSize: 15, color: AppColors.textGrey)),
            const SizedBox(height: 14),

            // الموقع المستخدم دلوقتي
            Obx(() {
              final city = ctrl.currentCity.value;
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Icon(Icons.place_rounded, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        city.isEmpty ? "لسه محدّدتش موقعك" : city,
                        style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textDark),
                      ),
                    ),
                  ],
                ),
              );
            }),

            const SizedBox(height: 14),

            // زر GPS
            Obx(() => ElevatedButton.icon(
                  onPressed: ctrl.isGpsLoading.value ? null : ctrl.useGps,
                  icon: ctrl.isGpsLoading.value
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.my_location_rounded),
                  label: Text(
                      ctrl.isGpsLoading.value
                          ? "بندوّر على موقعك..."
                          : "استخدام موقعي الحالي (GPS)",
                      style: const TextStyle(
                          fontFamily: 'Cairo', fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryFill,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 52),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                  ),
                )),

            // رسالة الخطأ + زرار الإعدادات لما يكون هو الحل
            Obx(() {
              if (ctrl.searchError.value.isEmpty) return const SizedBox.shrink();
              final canOpenSettings = ctrl.gpsStatus.value ==
                      LocationStatus.permissionDeniedForever ||
                  ctrl.gpsStatus.value == LocationStatus.servicesOff;
              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  children: [
                    Text(ctrl.searchError.value,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Colors.red, fontFamily: 'Cairo', fontSize: 12)),
                    if (canOpenSettings)
                      TextButton.icon(
                        onPressed: ctrl.openSystemSettings,
                        icon: const Icon(Icons.settings_rounded, size: 16),
                        label: Text(
                            ctrl.gpsStatus.value == LocationStatus.servicesOff
                                ? "افتح إعدادات الموقع"
                                : "افتح إعدادات التطبيق",
                            style: const TextStyle(
                                fontFamily: 'Cairo',
                                fontSize: 12,
                                fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
              );
            }),

            const SizedBox(height: 18),
            Row(children: [
              const Expanded(child: Divider()),
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 15),
                  child: Text("أو ابحث يدوياً",
                      style: TextStyle(
                          fontFamily: 'Cairo',
                          color: AppColors.textMuted,
                          fontSize: 12))),
              const Expanded(child: Divider())
            ]),
            const SizedBox(height: 14),

            // مربع البحث
            TextField(
              controller: searchCtrl,
              textAlign: TextAlign.right,
              onChanged: ctrl.onQueryChanged,
              decoration: InputDecoration(
                hintText: "اكتب اسم مدينتك هنا...",
                hintStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 14),
                prefixIcon: Obx(() => ctrl.isSearching.value
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2)))
                    : const Icon(Icons.search)),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none),
              ),
            ),

            const SizedBox(height: 8),

            // الاقتراحات: بتظهر وأنت بتكتب، من أي بلد
            Expanded(
              child: Obx(() {
                final items = ctrl.suggestions;
                if (items.isEmpty) {
                  return Center(
                    child: Text(
                      "اكتب أول حرفين من اسم المدينة وهتظهرلك الاقتراحات",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 12,
                          color: AppColors.textMuted),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.only(top: 4),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => Divider(
                      height: 1, color: AppColors.border.withOpacity(0.6)),
                  itemBuilder: (context, index) {
                    final place = items[index];
                    return ListTile(
                      dense: true,
                      leading: Icon(Icons.location_city_rounded,
                          size: 20, color: AppColors.primary),
                      title: Text(place.label,
                          style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textDark)),
                      onTap: () => ctrl.selectPlace(place),
                    );
                  },
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
