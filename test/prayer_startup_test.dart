import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/core/services/location_gateway.dart';
import 'package:ghiras/core/services/prayer_service.dart';

/// مصدر موقع بيرجع على طول: مفيش صلاحية (null).
class NullGateway implements LocationGateway {
  int fixCalls = 0;

  @override
  Future<LocationFix?> fix({Duration timeout = const Duration(seconds: 12)}) async {
    fixCalls++;
    return null;
  }

  @override
  Future<PlaceName?> nameFor(double lat, double lng) async => null;

  @override
  double distanceMeters(double lat1, double lng1, double lat2, double lng2) =>
      const DeviceLocationGateway().distanceMeters(lat1, lng1, lat2, lng2);
}

/// مصدر موقع بيعملّق: القراءة ما بترجعش أبدًا (GPS بطيء / خدمة مش بترد).
class HangingGateway implements LocationGateway {
  int fixCalls = 0;

  @override
  Future<LocationFix?> fix({Duration timeout = const Duration(seconds: 12)}) {
    fixCalls++;
    return Completer<LocationFix?>().future;
  }

  @override
  Future<PlaceName?> nameFor(double lat, double lng) async => null;

  @override
  double distanceMeters(double lat1, double lng1, double lat2, double lng2) =>
      const DeviceLocationGateway().distanceMeters(lat1, lng1, lat2, lng2);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Box box;

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('startup').path);
    box = await Hive.openBox('settings');
  });

  setUp(() async {
    await box.clear();
  });

  tearDown(() {
    if (Get.isRegistered<PrayerService>()) {
      Get.delete<PrayerService>(force: true);
    }
  });

  PrayerService service(LocationGateway gateway) => PrayerService(gateway: gateway)
    ..fixedNow = DateTime(2026, 12, 12, 14, 0);

  test('موقع محفوظ عمره أكتر من ١٢ ساعة وقراءة معلّقة: المواقيت تظهر فورًا',
      () async {
    await box.put('lastLat', 40.4168);
    await box.put('lastLng', -3.7038);
    await box.put('lastCountry', 'إسبانيا');
    await box.put('lastCity', 'مدريد، إسبانيا');
    // ١٨ ساعة قبل fixedNow: الموقع «قديم» فالتطبيق بيحاول يقرا واحد جديد.
    await box.put('lastFixedAt', '2026-12-11T20:00:00.000');

    final gateway = HangingGateway();
    final s = service(gateway);
    s.onInit();

    // مش بنستنى startup: قراءة الموقع معلّقة، وده بالظبط سيناريو الصفحة البيضا.
    unawaited(s.startup());
    await Future<void>.delayed(const Duration(milliseconds: 60));

    expect(s.prayerTimes.value, isNotNull,
        reason: 'المواقيت لازم تتحسب من الموقع المحفوظ قبل أي GPS');
    expect(s.isLoading.value, isFalse, reason: 'مفيش انتظار على شاشة تحميل');
    expect(s.currentCity.value, 'مدريد، إسبانيا');
    expect(gateway.fixCalls, 1, reason: 'القراءة الجديدة بتبدأ، بس مش بيتستنى');
  });

  test('مفيش موقع محفوظ خالص ومن غير صلاحية: مواقيت القاهرة فورًا', () async {
    final gateway = NullGateway();
    final s = service(gateway);

    await s.startup();

    expect(s.prayerTimes.value, isNotNull);
    expect(s.isLoading.value, isFalse);
    expect(s.currentCity.value, 'القاهرة (موقع افتراضي)');
    expect(s.placeStale.value, isTrue);
    expect(gateway.fixCalls, greaterThanOrEqualTo(1));
  });

  test('قراءة موقع جديدة بعد الإقلاع بتحدّث المكان والمواقيت', () async {
    await box.put('lastLat', 40.4168);
    await box.put('lastLng', -3.7038);
    await box.put('lastCity', 'مدريد، إسبانيا');
    await box.put('lastFixedAt', '2026-12-11T20:00:00.000');

    final gateway = _FixedGateway();
    final s = service(gateway);

    await s.startup();

    expect(s.currentCity.value, 'باريس، فرنسا');
    expect(box.get('lastLat'), 48.8566);
    expect(box.get('lastLng'), 2.3522);
  });
}

class _FixedGateway implements LocationGateway {
  @override
  Future<LocationFix?> fix({Duration timeout = const Duration(seconds: 12)}) async =>
      const LocationFix(lat: 48.8566, lng: 2.3522, accuracyM: 20);

  @override
  Future<PlaceName?> nameFor(double lat, double lng) async =>
      const PlaceName(label: 'باريس، فرنسا', city: 'باريس', country: 'فرنسا');

  @override
  double distanceMeters(double lat1, double lng1, double lat2, double lng2) =>
      const DeviceLocationGateway().distanceMeters(lat1, lng1, lat2, lng2);
}
