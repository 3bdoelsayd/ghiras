import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'package:ghiras/core/services/location_service.dart';

void main() {
  group('statusFor: قرار واحد لكل حالة نظام', () {
    test('الخدمة مقفولة تغلب على الإذن', () {
      expect(
        LocationService.statusFor(
          serviceEnabled: false,
          permission: LocationPermission.whileInUse,
        ),
        LocationStatus.servicesOff,
      );
    });

    test('إذن مرفوض نهائي', () {
      expect(
        LocationService.statusFor(
          serviceEnabled: true,
          permission: LocationPermission.deniedForever,
        ),
        LocationStatus.permissionDeniedForever,
      );
    });

    test('إذن مرفوض عادي', () {
      expect(
        LocationService.statusFor(
          serviceEnabled: true,
          permission: LocationPermission.denied,
        ),
        LocationStatus.permissionDenied,
      );
    });

    test('إذن ممنوح', () {
      expect(
        LocationService.statusFor(
          serviceEnabled: true,
          permission: LocationPermission.always,
        ),
        LocationStatus.ok,
      );
    });
  });

  group('isStale', () {
    test('مفيش وقت يعني قديم', () {
      expect(LocationService.isStale(null), isTrue);
    });

    test('قراية من ١٠ دقايق تبقى جديدة', () {
      expect(
        LocationService.isStale(
            DateTime.now().subtract(const Duration(minutes: 10))),
        isFalse,
      );
    });

    test('قراية من يوم تبقى قديمة', () {
      expect(
        LocationService.isStale(
            DateTime.now().subtract(const Duration(days: 1))),
        isTrue,
      );
    });

    test('عتبة القراية القريبة ٣٠ دقيقة', () {
      final five = DateTime.now().subtract(const Duration(minutes: 5));
      expect(LocationService.isStale(five, maxAge: LocationService.freshEnough),
          isFalse);
      final hour = DateTime.now().subtract(const Duration(hours: 1));
      expect(LocationService.isStale(hour, maxAge: LocationService.freshEnough),
          isTrue);
    });
  });
}
