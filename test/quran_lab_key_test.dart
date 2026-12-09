import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/tasmee/quran_lab_service.dart';
import 'package:hive/hive.dart';

/// مفتاح محرك التسميع: الأولوية، والحفظ في صندوق الإعدادات، والمسح.
void main() {
  setUpAll(() async {
    final dir = Directory.systemTemp.createTempSync('ghiras_engine_key');
    Hive.init(dir.path);
    await Hive.openBox('settings');
  });

  tearDownAll(() async {
    await Hive.close();
  });

  setUp(() => QuranLabService.keyOverride = null);

  test('من غير مفتاح المحرك مش متاح', () {
    expect(QuranLabService().hasKey, isFalse);
  });

  test('المفتاح المحفوظ بيكفي، والصريح بيكسب عليه', () {
    QuranLabService.keyOverride = 'stored-key';
    expect(QuranLabService().hasKey, isTrue);
    expect(QuranLabService(key: 'explicit').hasKey, isTrue);
  });

  test('الحفظ بيخزّن المفتاح مقصوص وبيقراه عند البدء', () async {
    expect(await QuranLabService.saveKey('  qlk_test_123  '), isTrue);
    expect(Hive.box('settings').get(QuranLabService.storageKey), 'qlk_test_123');

    // كأن التطبيق بدأ من جديد: مفيش مفتاح في الذاكرة، بيقراه من الصندوق.
    QuranLabService.keyOverride = null;
    QuranLabService.loadStoredKey();
    expect(QuranLabService().hasKey, isTrue);
  });

  test('مسح المفتاح بيرجّع المحرك مقفول', () async {
    await QuranLabService.saveKey('');
    expect(Hive.box('settings').get(QuranLabService.storageKey), isNull);
    expect(QuranLabService().hasKey, isFalse);
  });

  test('مفتاح البناء بيكسب على مفتاح قديم محفوظ على الجهاز', () {
    expect(
      QuranLabService.resolveKey(fromBuild: 'build-key', stored: 'old-stored'),
      'build-key',
    );
    expect(
      QuranLabService.resolveKey(
          explicit: 'explicit', fromBuild: 'build-key', stored: 'old'),
      'explicit',
    );
    expect(QuranLabService.resolveKey(stored: 'old-stored'), 'old-stored');
    expect(QuranLabService.resolveKey(fromBuild: '', stored: 'old-stored'),
        'old-stored');
    expect(QuranLabService.resolveKey(), '');
  });
}
