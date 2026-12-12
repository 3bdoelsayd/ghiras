import 'package:dio/dio.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// نتيجة محاولة تحديد الموقع.
enum LocationStatus {
  /// فيه إحداثيات صالحة.
  ok,

  /// المستخدم رفض الإذن (ممكن يتسأل تاني).
  permissionDenied,

  /// المستخدم رفض الإذن «ما تسألنيش تاني»: الحل إنه يفتح إعدادات التطبيق.
  permissionDeniedForever,

  /// خدمة الموقع (GPS) مقفولة من نظام التشغيل.
  servicesOff,

  /// الإذن تمام بس مفيش إشارة ومفيش آخر موقع معروف.
  unavailable,
}

/// مكان جاهز للاستخدام: إحداثيات واسم يتعرض للقارئ.
class GeoPlace {
  const GeoPlace({
    required this.lat,
    required this.lng,
    required this.label,
    this.city = '',
    this.country = '',
    this.fromLastKnown = false,
    this.fixedAt,
    this.accuracy = 0,
  });

  final double lat;
  final double lng;

  /// الاسم اللي بيتعرض: «الإسكندرية، مصر».
  final String label;
  final String city;
  final String country;

  /// الإحداثيات دي جاية من آخر موقع معروف مش من قراءة جديدة.
  final bool fromLastKnown;
  final DateTime? fixedAt;

  /// دقة القراءة بالمتر (٠ لو مش معروفة).
  final double accuracy;

  @override
  String toString() => 'GeoPlace($label, $lat, $lng, last=$fromLastKnown)';
}

class LocationOutcome {
  const LocationOutcome(this.status, [this.place]);

  final LocationStatus status;
  final GeoPlace? place;

  bool get ok => status == LocationStatus.ok && place != null;
}

/// مصدر واحد للموقع في التطبيق كله: القبلة والمواقيت وشاشة اختيار الموقع.
///
/// قبل كده كل شاشة كانت بتعمل إذنها وقراءتها لوحدها، وبتحط القاهرة لما تفشل
/// من غير ما تقول. هنا بقى فيه قرار واحد واضح لكل حالة، والاسم بيتعرض.
class LocationService {
  /// قراءة أحدث من كده تعتبر جديدة، وما نطلبش قراءة جديدة عشان البطارية.
  static const Duration freshEnough = Duration(minutes: 30);

  /// الموقع المحفوظ يقعد صالح للصلوات ١٢ ساعة، بعدها بنحاول نحدّثه.
  static const Duration storedMaxAge = Duration(hours: 12);

  static const Duration fixTimeout = Duration(seconds: 20);

  static const String _userAgent = 'GhirasQuran/1.0 (Flutter; prayer times)';

  static final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 8),
    receiveTimeout: const Duration(seconds: 8),
    headers: {
      'User-Agent': _userAgent,
      'Accept': 'application/json',
    },
  ));

  /// القرار من حالة النظام: خدمة الموقع شغالة؟ والإذن إيه؟
  ///
  /// دالة صافية عشان تتختبر من غير جهاز.
  static LocationStatus statusFor({
    required bool serviceEnabled,
    required LocationPermission permission,
  }) {
    if (!serviceEnabled) return LocationStatus.servicesOff;
    if (permission == LocationPermission.deniedForever) {
      return LocationStatus.permissionDeniedForever;
    }
    if (permission == LocationPermission.denied) {
      return LocationStatus.permissionDenied;
    }
    return LocationStatus.ok;
  }

  /// القراءة دي قديمة؟
  static bool isStale(DateTime? fixedAt, {Duration maxAge = storedMaxAge}) {
    if (fixedAt == null) return true;
    return DateTime.now().difference(fixedAt) > maxAge;
  }

  /// بيحدد الموقع: إذن، وبعدين قراءة جديدة، وبعدين آخر موقع معروف كخطة بديلة.
  static Future<LocationOutcome> locate({bool requestPermission = true}) async {
    var serviceEnabled = false;
    try {
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
    } catch (_) {}

    var permission = LocationPermission.denied;
    try {
      permission = await Geolocator.checkPermission();
    } catch (_) {}

    if (permission == LocationPermission.denied && requestPermission) {
      try {
        permission = await Geolocator.requestPermission();
      } catch (_) {}
    }

    final status = statusFor(
      serviceEnabled: serviceEnabled,
      permission: permission,
    );
    if (status != LocationStatus.ok) return LocationOutcome(status);

    // آخر موقع معروف: أسرع بكتير من قراءة جديدة، ولو حديث بناخده.
    Position? last;
    try {
      last = await Geolocator.getLastKnownPosition();
    } catch (_) {}
    if (last != null && !isStale(last.timestamp, maxAge: freshEnough)) {
      return LocationOutcome(
        LocationStatus.ok,
        await _placeOf(last.latitude, last.longitude,
            fixedAt: last.timestamp,
            fromLastKnown: true,
            accuracy: last.accuracy),
      );
    }

    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
        timeLimit: fixTimeout,
      );
      return LocationOutcome(
        LocationStatus.ok,
        await _placeOf(position.latitude, position.longitude,
            fixedAt: position.timestamp, accuracy: position.accuracy),
      );
    } catch (_) {
      // جوّه البيت القراءة بكتير بتفشل: بنرجع لآخر موقع معروف لو موجود،
      // وأحسن نقول إنه قديم من إننا نعلّق على سبينر.
      if (last != null) {
        return LocationOutcome(
          LocationStatus.ok,
          await _placeOf(last.latitude, last.longitude,
              fixedAt: last.timestamp, fromLastKnown: true),
        );
      }
      return const LocationOutcome(LocationStatus.unavailable);
    }
  }

  static Future<GeoPlace> _placeOf(
    double lat,
    double lng, {
    DateTime? fixedAt,
    bool fromLastKnown = false,
    double accuracy = 0,
  }) async {
    final named = await nameOf(lat, lng);
    return GeoPlace(
      lat: lat,
      lng: lng,
      label: named?.label ?? 'موقعي الحالي',
      city: named?.city ?? '',
      country: named?.country ?? '',
      fromLastKnown: fromLastKnown,
      fixedAt: fixedAt,
      accuracy: accuracy,
    );
  }

  /// اسم المكان مقسوم: الاسم المعروض والمدينة والبلد.
  static Future<GeoPlace?> nameOf(double lat, double lng) async {
    for (final locale in const ['ar', 'en']) {
      try {
        await setLocaleIdentifier(locale);
        final marks = await placemarkFromCoordinates(lat, lng);
        if (marks.isEmpty) continue;
        final p = marks.first;
        final city = (p.locality ?? p.subAdministrativeArea ?? '').trim();
        final country = (p.country ?? '').trim();
        final parts = <String>[];
        void add(String? value) {
          final text = (value ?? '').trim();
          if (text.isNotEmpty && !parts.contains(text)) parts.add(text);
        }

        add(city);
        add(country);
        if (parts.isEmpty) continue;
        return GeoPlace(
          lat: lat,
          lng: lng,
          label: parts.join('، '),
          city: city,
          country: country,
        );
      } catch (_) {}
    }
    return null;
  }

  /// اسم المكان اللي بيتعرض للقارئ، عربي الأول وبعدين إنجليزي.
  static Future<String?> labelFor(double lat, double lng) async {
    for (final locale in const ['ar', 'en']) {
      try {
        await setLocaleIdentifier(locale);
        final marks = await placemarkFromCoordinates(lat, lng);
        if (marks.isEmpty) continue;
        final p = marks.first;
        final parts = <String>[];
        void add(String? value) {
          final text = (value ?? '').trim();
          if (text.isNotEmpty && !parts.contains(text)) parts.add(text);
        }

        add(p.subLocality);
        add(p.locality ?? p.subAdministrativeArea);
        add(p.administrativeArea);
        add(p.country);
        if (parts.isNotEmpty) return parts.join('، ');
      } catch (_) {}
    }
    return null;
  }

  /// اقتراحات المدن وأنت بتكتب، من كل البلاد مش من بلد واحد.
  ///
  /// المصدر الأول خريطة الشوارع المفتوحة (Nominatim) لأنها مجانية ومن غير
  /// مفتاح وبتغطي كل البلاد. لو الشبكة مش متاحة بنرجع لجوجيكودينج الجهاز
  /// عشان البحث يفضل شغال.
  static Future<List<GeoPlace>> searchCities(String query, {int limit = 8}) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    try {
      final response = await _dio.get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {
          'q': q,
          'format': 'jsonv2',
          'addressdetails': 1,
          'limit': limit,
          'accept-language': 'ar',
        },
      );
      final data = response.data;
      if (data is List) {
        final out = <GeoPlace>[];
        for (final item in data) {
          if (item is! Map) continue;
          final lat = double.tryParse('${item['lat']}');
          final lng = double.tryParse('${item['lon']}');
          if (lat == null || lng == null) continue;
          final address = item['address'] is Map
              ? Map<String, dynamic>.from(item['address'] as Map)
              : const <String, dynamic>{};
          final city = (address['city'] ??
                  address['town'] ??
                  address['village'] ??
                  address['municipality'] ??
                  address['state'] ??
                  item['name'] ??
                  q)
              .toString();
          final country = (address['country'] ?? '').toString();
          out.add(GeoPlace(
            lat: lat,
            lng: lng,
            city: city,
            country: country,
            label: country.isEmpty ? city : '$city، $country',
          ));
        }
        if (out.isNotEmpty) return out;
      }
    } catch (_) {}

    try {
      await setLocaleIdentifier('ar');
      final locations = await locationFromAddress(q);
      if (locations.isNotEmpty) {
        return [
          for (final l in locations.take(limit))
            GeoPlace(lat: l.latitude, lng: l.longitude, label: q, city: q),
        ];
      }
    } catch (_) {}
    return const [];
  }

  /// شاشة إعدادات التطبيق: للحالة «ما تسألنيش تاني».
  static Future<bool> openAppSettings() async {
    try {
      return await Geolocator.openAppSettings();
    } catch (_) {
      return false;
    }
  }

  /// شاشة إعدادات الموقع في النظام: لما الخدمة نفسها تكون مقفولة.
  static Future<bool> openLocationSettings() async {
    try {
      return await Geolocator.openLocationSettings();
    } catch (_) {
      return false;
    }
  }
}
