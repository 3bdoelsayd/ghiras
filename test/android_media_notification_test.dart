import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// حراسة على إعدادات التشغيل في الخلفية وأيقونة الإشعار على أندرويد:
/// - أيقونة شريط الحالة لازم تكون موجودة بكل الكثافات وأحادية اللون.
/// - الـmedia session لازم تفضل foreground وقت الـpause (سبب توقف الصوت
///   بعد قفل الشاشة على أندرويد 12+).
/// - الـmanifest لازم يعلن الخدمة والصلاحيات الصح.
void main() {
  late String mainDart;
  late String manifest;

  setUpAll(() {
    mainDart = File('lib/main.dart').readAsStringSync();
    manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  });

  int pngWidth(Uint8List bytes) =>
      ByteData.sublistView(bytes, 16, 20).getUint32(0);
  int pngHeight(Uint8List bytes) =>
      ByteData.sublistView(bytes, 20, 24).getUint32(0);

  test('أيقونة الإشعار موجودة بكل الكثافات بالمقاس الصح', () {
    const sizes = <String, int>{
      'mdpi': 24,
      'hdpi': 36,
      'xhdpi': 48,
      'xxhdpi': 72,
      'xxxhdpi': 96,
    };
    sizes.forEach((density, px) {
      final f = File('android/app/src/main/res/drawable-$density/ic_stat_ghiras.png');
      expect(f.existsSync(), isTrue, reason: 'ناقص $density');
      final bytes = f.readAsBytesSync();
      expect(pngWidth(bytes), px);
      expect(pngHeight(bytes), px);
    });
  });

  test('البلجن بيستخدم أيقونة غراس مش أيقونة فلاتر', () {
    expect(mainDart.contains("androidNotificationIcon: 'drawable/ic_stat_ghiras'"),
        isTrue);
    expect(mainDart.contains('androidNotificationIcon: \'mipmap/ic_launcher\''),
        isFalse);
    expect(
        File('lib/core/services/notification_service.dart')
            .readAsStringSync()
            .contains('@drawable/ic_stat_ghiras'),
        isTrue);
  });

  test('أيقونة التشغيل ما بقتش شعار فلاتر الافتراضي', () {
    // شعار فلاتر الافتراضي كان ١٤٤٣ بايت على ١٩٢px؛ أيقونة غراس الحقيقية
    // أكبر بكتير وبمقاسات كل كثافة.
    const launcher = <String, int>{
      'mdpi': 48,
      'hdpi': 72,
      'xhdpi': 96,
      'xxhdpi': 144,
      'xxxhdpi': 192,
    };
    launcher.forEach((density, px) {
      final f = File('android/app/src/main/res/mipmap-$density/ic_launcher.png');
      expect(f.existsSync(), isTrue);
      final bytes = f.readAsBytesSync();
      expect(pngWidth(bytes), px, reason: density);
      expect(bytes.length, greaterThan(2000), reason: '$density لسه شعار فلاتر');
    });
  });

  test('التشغيل بيتوقف لما التلاوة تخلص (تفكيك الـwake lock)', () {
    expect(mainDart.contains('ProcessingState.completed'), isTrue);
    expect(mainDart.contains('audioPlayer.stop()'), isTrue);
  });

  test('الخدمة تفضل foreground وقت الـpause', () {
    expect(mainDart.contains('androidStopForegroundOnPause: false'), isTrue);
    expect(mainDart.contains('androidNotificationOngoing: true'), isTrue);
  });

  test('الmanifest فيه الخدمة والصلاحيات المطلوبة للتشغيل في الخلفية', () {
    expect(manifest.contains('android.permission.WAKE_LOCK'), isTrue);
    expect(manifest.contains('android.permission.FOREGROUND_SERVICE'), isTrue);
    expect(manifest.contains('android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK'),
        isTrue);
    expect(manifest.contains('com.ryanheise.audioservice.AudioService'), isTrue);
    expect(manifest.contains('android:foregroundServiceType="mediaPlayback"'),
        isTrue);
    // القفل/الخروج من قائمة التطبيقات ما يوقفش الخدمة
    expect(manifest.contains('android:stopWithTask="false"'), isTrue);
  });
}
