import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/core/services/location_gateway.dart';
import 'package:ghiras/core/services/prayer_service.dart';

/// نسخة ثابتة من مصدر الموقع: بنحدد القراءة والاسم، وبنعدّ الكام مرة اتقرأ.
class FakeGateway implements LocationGateway {
  FakeGateway({this.fixResult, this.nameResult, this.accuracy = 20});

  LocationFix? fixResult;
  PlaceName? nameResult;
  double accuracy;
  int fixCalls = 0;

  @override
  Future<LocationFix?> fix({Duration timeout = const Duration(seconds: 12)}) async {
    fixCalls++;
    final f = fixResult;
    if (f == null) return null;
    return LocationFix(lat: f.lat, lng: f.lng, accuracyM: accuracy);
  }

  @override
  Future<PlaceName?> nameFor(double lat, double lng) async => nameResult;

  @override
  double distanceMeters(double lat1, double lng1, double lat2, double lng2) =>
      const DeviceLocationGateway().distanceMeters(lat1, lng1, lat2, lng2);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Box box;
  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('travel').path);
    box = await Hive.openBox('settings');
  });

  setUp(() async {
    await box.clear();
    // مدريد، إسبانيا — نقطة البداية.
    await box.put('lastLat', 40.4168);
    await box.put('lastLng', -3.7038);
    await box.put('lastCountry', 'إسبانيا');
    await box.put('lastCity', 'مدريد، إسبانيا');
    await box.put('lastFixedAt', '2026-12-12T10:00:00.000');
  });

  tearDown(() {
    if (Get.isRegistered<PrayerService>()) {
      Get.delete<PrayerService>(force: true);
    }
  });

  /// الخدمة بتحاول تتتبع السفر لوحدها أول ما تتهيّأ (زي فتح التطبيق)،
  /// فبنستنى المحاولة دي قبل ما نختبر اللي بعدها.
  Future<PrayerService> service(FakeGateway gateway) async {
    final s = PrayerService(gateway: gateway)
      ..fixedNow = DateTime(2026, 12, 12, 14, 0);
    s.onInit();
    // الشغل بقى بعد أول frame، فبنشغّله بنفسه في الاختبار.
    await s.startup();
    return s;
  }

  test('مدريد → باريس بنفس التوقيت: الإحداثيات والاسم والمواقيت بتتغير', () async {
    final gateway = FakeGateway(
      fixResult: const LocationFix(lat: 48.8566, lng: 2.3522),
      nameResult:
          const PlaceName(label: 'باريس، فرنسا', city: 'باريس', country: 'فرنسا'),
    );
    // مواقيت مدريد الأول (من غير حركة) عشان نقارن.
    final madrid = await service(FakeGateway(
      fixResult: const LocationFix(lat: 40.4168, lng: -3.7038),
      nameResult: const PlaceName(
          label: 'مدريد، إسبانيا', city: 'مدريد', country: 'إسبانيا'),
    ));
    final madridFajr = madrid.prayerTimes.value!.fajr;

    // وبعدين باريس.
    final prayer = await service(gateway);
    await prayer.refreshLocationNow();

    expect(box.get('lastLat'), closeTo(48.8566, 1e-6));
    expect(box.get('lastLng'), closeTo(2.3522, 1e-6));
    expect(box.get('lastCountry'), 'فرنسا');
    expect(box.get('lastCity'), 'باريس، فرنسا');
    expect(prayer.currentCity.value, 'باريس، فرنسا');
    // المواقيت اتحسبت من جديد على باريس.
    expect(prayer.prayerTimes.value, isNotNull);
    expect(prayer.prayerTimes.value!.fajr, isNot(madridFajr));
  });

  test('الصلاحية مرفوضة: بيفضل على آخر مكان معروف مع تنبيه', () async {
    final gateway = FakeGateway(fixResult: null);
    final prayer = await service(gateway);

    await prayer.refreshLocationNow();

    expect(prayer.placeStale.value, isTrue);
    expect(box.get('lastCountry'), 'إسبانيا');
    expect(box.get('lastCity'), 'مدريد، إسبانيا');
  });

  test('الموقع اليدوي: مفيش أي قراءة ومفيش طلب صلاحية', () async {
    await box.put('useManualLocation', true);
    await box.put('manualLat', 30.0444);
    await box.put('manualLng', 31.2357);
    await box.put('manualCity', 'القاهرة، مصر');
    final gateway = FakeGateway(
      fixResult: const LocationFix(lat: 48.8566, lng: 2.3522),
    );
    final prayer = await service(gateway);

    await prayer.refreshLocationNow();

    expect(gateway.fixCalls, 0);
    expect(prayer.currentCity.value, 'القاهرة، مصر');
  });

  test('سفر كبير بنفس البلد والتوقيت بيتكشف بالمسافة', () async {
    await box.put('lastLat', 30.0444);
    await box.put('lastLng', 31.2357);
    await box.put('lastCountry', 'مصر');
    await box.put('lastCity', 'القاهرة، مصر');
    final gateway = FakeGateway(
      fixResult: const LocationFix(lat: 31.2001, lng: 29.9187),
      nameResult:
          const PlaceName(label: 'الإسكندرية، مصر', city: 'الإسكندرية', country: 'مصر'),
    );
    final prayer = await service(gateway);

    await prayer.refreshLocationNow();
    expect(box.get('lastCity'), 'الإسكندرية، مصر');
  });

  test('٣٠ دقيقة حد أدنى بين المحاولات، وزرار التحديث بيتخطاها', () async {
    final gateway = FakeGateway(
      fixResult: const LocationFix(lat: 48.8566, lng: 2.3522),
      nameResult:
          const PlaceName(label: 'باريس، فرنسا', city: 'باريس', country: 'فرنسا'),
    );
    final prayer = await service(gateway);

    // onInit عمل محاولة واحدة.
    expect(gateway.fixCalls, 1);

    // محاولة تانية فوراً: مفيش قراءة جديدة.
    await prayer.followTravel();
    expect(gateway.fixCalls, 1);

    // التحديث اليدوي بيتخطى الـthrottle.
    await prayer.refreshLocationNow();
    expect(gateway.fixCalls, 2);
  });

  test('قراءة مش دقيقة (أكتر من ٥ كم) ما بتغيّرش حاجة', () async {
    final gateway = FakeGateway(
      fixResult: const LocationFix(lat: 48.8566, lng: 2.3522),
      nameResult:
          const PlaceName(label: 'باريس، فرنسا', city: 'باريس', country: 'فرنسا'),
      accuracy: 8000,
    );
    final prayer = await service(gateway);

    await prayer.refreshLocationNow();
    expect(box.get('lastCountry'), 'إسبانيا');
  });

  test('لو الـgeocode فشل ما بنمسحش الاسم القديم', () async {
    final gateway = FakeGateway(
      fixResult: const LocationFix(lat: 48.8566, lng: 2.3522),
      nameResult: null,
    );
    final prayer = await service(gateway);

    await prayer.refreshLocationNow();
    // الإحداثيات اتحدثت، والاسم فضل زي ما هو.
    expect(box.get('lastLat'), closeTo(48.8566, 1e-6));
    expect(box.get('lastCity'), 'مدريد، إسبانيا');
  });
}
