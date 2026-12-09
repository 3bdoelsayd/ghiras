import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/reminders/logic/zekr_audio.dart';
import 'package:ghiras/features/reminders/models/zekr_reminder_settings.dart';

/// صوت الذكر بيتشغّل من الإشعار نفسه، فملفاته لازم تبقى في res/raw. الملفات
/// نفسها مش في الريبو (تسجيلات القارئ)، والاختبارات دي بتتأكد إن اللي
/// متسجّل في [ZekrAudio] هو بالظبط اللي على القرص.
void main() {
  const rawDir = 'android/app/src/main/res/raw';

  test('كل ملف صوت متسجّل موجود فعلاً في res/raw', () {
    for (final name in ZekrAudio.bundledRawSounds) {
      expect(
        File('$rawDir/$name.mp3').existsSync(),
        isTrue,
        reason: '$name متسجّل في ZekrAudio بس مفيش ملف في $rawDir',
      );
    }
  });

  test('أي ملف zekr في res/raw متسجّل، وإلا التذكير مش هيشغّله', () {
    final dir = Directory(rawDir);
    if (!dir.existsSync()) return;

    for (final file in dir.listSync().whereType<File>()) {
      final fileName = file.uri.pathSegments.last;
      if (!fileName.startsWith('zekr_')) continue;
      final name = fileName.split('.').first;
      expect(
        ZekrAudio.bundledRawSounds.contains(name),
        isTrue,
        reason: '$fileName موجود في $rawDir بس مش متسجّل في '
            'ZekrAudio.bundledRawSounds، فالتذكير هيطلع بنغمة النظام',
      );
    }
  });

  test('اسم الصوت والقناة لكل قارئ وذكر من غير تصادم', () {
    final rawNames = <String>{};
    final channelIds = <String>{};

    for (final reciter in ZekrReciter.values) {
      for (final item in ZekrItem.values) {
        final raw = ZekrAudio.rawName(reciter, item);
        expect(rawNames.add(raw), isTrue, reason: raw);
        expect(channelIds.add(ZekrAudio.channelId(reciter, item)), isTrue);
        expect(ZekrAudio.channelId(reciter, item), startsWith(raw));
      }
    }

    expect(rawNames.length, ZekrReciter.values.length * ZekrItem.values.length);
  });

  test('اسم الصوت بيرجع بس لما الملف متسجّل كمتضمّن', () {
    for (final reciter in ZekrReciter.values) {
      for (final item in ZekrItem.values) {
        expect(
          ZekrAudio.rawSoundName(reciter, item) != null,
          ZekrAudio.isBundled(reciter, item),
        );
        expect(
          ZekrAudio.iOSSoundName(reciter, item) != null,
          ZekrAudio.isBundled(reciter, item),
        );
      }
    }
  });

  test('ملفات صوت الذكر مستثناة من git', () {
    final ignore = File('.gitignore').readAsStringSync();

    expect(ignore.contains('android/app/src/main/res/raw/zekr_'), isTrue);
  });

  test('التذكير بيرن بصوت الذكر بتاعه من ملفات متضمّنة', () {
    expect(ZekrAudio.bundledRawSounds.length, 2);
    expect(ZekrAudio.hasAnyBundledSound, isTrue);

    for (final reciter in ZekrReciter.values) {
      for (final item in ZekrItem.values) {
        final raw = ZekrAudio.rawSoundName(reciter, item);
        expect(raw, isNotNull, reason: item.id);
        expect(ZekrAudio.iOSSoundName(reciter, item), '$raw.wav');
      }
    }
  });

  test('ملفات صوت iOS موجودة في ios/Runner بالصيغة اللي iOS بيقبلها', () {
    expect(ZekrAudio.iOSBundleFiles, {
      'zekr_qatami_salawat.wav',
      'zekr_qatami_subhan_allah.wav',
    });

    for (final fileName in ZekrAudio.iOSBundleFiles) {
      final file = File('ios/Runner/$fileName');
      expect(file.existsSync(), isTrue,
          reason: 'مفيش ios/Runner/$fileName، فالتذكير على الآيفون '
              'هيرجع لنغمة النظام');
      expect(file.lengthSync() > 1000, isTrue, reason: fileName);
    }
  });

  test('ملفات صوت iOS مسجّلة في Resources عشان تنزل في جذر الحزمة', () {
    final pbx =
        File('ios/Runner.xcodeproj/project.pbxproj').readAsStringSync();

    for (final fileName in ZekrAudio.iOSBundleFiles) {
      expect(pbx.contains('$fileName in Resources'), isTrue,
          reason: '$fileName مش في Resources build phase، مش هيدخل الحزمة');
      expect(pbx.contains('path = $fileName;'), isTrue,
          reason: '$fileName مش مسجّل كملف في مشروع Xcode');
    }
  });

  test('اسم صوت iOS بيرجّع ملف موجود على القرص لكل ذكر', () {
    for (final reciter in ZekrReciter.values) {
      for (final item in ZekrItem.values) {
        final ios = ZekrAudio.iOSSoundName(reciter, item);
        expect(ios, isNotNull, reason: item.id);
        expect(ios, endsWith('.wav'), reason: item.id);
        expect(File('ios/Runner/$ios').existsSync(), isTrue, reason: ios);
      }
    }
  });

  test('مفيش mp3 في حزمة iOS (iOS مش بيدعمه كصوت إشعار)', () {
    final dir = Directory('ios/Runner');
    final strays = dir
        .listSync()
        .whereType<File>()
        .map((f) => f.uri.pathSegments.last)
        .where((name) => name.startsWith('zekr_') && name.endsWith('.mp3'))
        .toList();
    expect(strays, isEmpty, reason: strays.join(', '));
  });

  test('ملفين الصوت متضمّنين في git عشان يوصلوه مع الـ pull', () {
    final ignore = File('.gitignore').readAsStringSync();

    for (final name in ZekrAudio.bundledRawSounds) {
      expect(
        ignore.contains('!android/app/src/main/res/raw/$name.mp3'),
        isTrue,
        reason: '$name.mp3 لازم يكون مستثنى من الـ ignore',
      );
    }
  });

  test('قنوات التذكير بقت على النسخة ٢ والقنوات القديمة بتتشال', () {
    expect(ZekrAudio.channelVersion, 2);

    final current = <String>{};
    for (final reciter in ZekrReciter.values) {
      for (final item in ZekrItem.values) {
        final id = ZekrAudio.channelId(reciter, item);
        current.add(id);
        expect(id, endsWith('_v2'));
      }
    }

    // كل قناة قديمة معرّفها بـ v1 ومش متعارض مع أي قناة حالية
    expect(ZekrAudio.legacyChannelIds.length, 5);
    for (final id in ZekrAudio.legacyChannelIds) {
      expect(id, endsWith('_v1'));
      expect(current.contains(id), isFalse, reason: id);
    }
  });

  test('اسم القناة ووصفها بيوصفوا اللي بيحصل فعلاً', () {
    for (final item in ZekrItem.values) {
      expect(ZekrAudio.channelName(item), contains(item.label));
      expect(
        ZekrAudio.channelDescription(ZekrReciter.qatami, item),
        contains(ZekrReciter.qatami.label),
      );
    }
  });
}
