import 'dart:math' as math;

import 'location_service.dart';

/// قراءة موقع واحدة: إحداثيات ودقتها.
class LocationFix {
  const LocationFix({
    required this.lat,
    required this.lng,
    this.accuracyM = 0,
  });

  final double lat;
  final double lng;

  /// دقة القراءة بالمتر. صفر يعني مش معروفة.
  final double accuracyM;
}

/// اسم المكان: المدينة والبلد والاسم اللي بيتعرض.
class PlaceName {
  const PlaceName({required this.label, this.city = '', this.country = ''});

  final String label;
  final String city;
  final String country;
}

/// المصدر اللي المواقيت بتاخد منه الموقع. مفصولة عشان نقدر نحقن نسخة ثابتة
/// في الاختبارات (سفر مدريد/باريس مثلاً) من غير GPS ولا شبكة.
abstract class LocationGateway {
  /// قراءة واحدة بس. null يعني مفيش صلاحية أو القراءة فشلت.
  Future<LocationFix?> fix({Duration timeout = const Duration(seconds: 12)});

  /// اسم المكان لإحداثيات. null يعني الـgeocode فشل.
  Future<PlaceName?> nameFor(double lat, double lng);

  /// المسافة بالمتر بين نقطتين.
  double distanceMeters(double lat1, double lng1, double lat2, double lng2);
}

/// النسخة الحقيقية: LocationService (geolocator) والـgeocode بتاع النظام.
class DeviceLocationGateway implements LocationGateway {
  const DeviceLocationGateway();

  @override
  Future<LocationFix?> fix({Duration timeout = const Duration(seconds: 12)}) async {
    try {
      final outcome = await LocationService.locate().timeout(timeout);
      final place = outcome.place;
      if (!outcome.ok || place == null) return null;
      return LocationFix(
        lat: place.lat,
        lng: place.lng,
        accuracyM: place.accuracy,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<PlaceName?> nameFor(double lat, double lng) async {
    final place = await LocationService.nameOf(lat, lng);
    if (place == null) return null;
    return PlaceName(
      label: place.label,
      city: place.city,
      country: place.country,
    );
  }

  @override
  double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
    // Haversine: نفس اللي geolocator بيعمله، ومن غير ما نستورد الـplugin هنا.
    const earthRadius = 6371000.0;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLng = (lng2 - lng1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180) *
            math.cos(lat2 * math.pi / 180) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }
}
