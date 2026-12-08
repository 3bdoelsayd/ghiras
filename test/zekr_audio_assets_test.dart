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
}
