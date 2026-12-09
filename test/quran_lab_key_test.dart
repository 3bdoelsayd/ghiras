import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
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

  setUp(() {
    QuranLabService.keyOverride = null;
    QuranLabService.assetKey = '';
  });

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

  test('مفتاح الملف الجاي مع التطبيق بينزل تحت البناء وفوق المحفوظ', () {
    expect(
      QuranLabService.resolveKey(
          fromBuild: 'build', fromAsset: 'asset', stored: 'stored'),
      'build',
    );
    expect(
      QuranLabService.resolveKey(fromAsset: 'asset', stored: 'stored'),
      'asset',
    );
    expect(QuranLabService.resolveKey(stored: 'stored'), 'stored');
    expect(
        QuranLabService.resolveKey(fromAsset: '', stored: 'stored'), 'stored');
    expect(QuranLabService.resolveKey(), '');
  });

  test('قراءة ملف المفتاح: QURANLAB_KEY أو key أو توكن خام', () {
    expect(
        QuranLabService.parseKeyAsset('{"QURANLAB_KEY": "qlk_abc"}'), 'qlk_abc');
    expect(QuranLabService.parseKeyAsset('{"key": " qlk_abc "}'), 'qlk_abc');
    expect(QuranLabService.parseKeyAsset('"qlk_abc"'), 'qlk_abc');
    expect(QuranLabService.parseKeyAsset('  qlk_abc123  '), 'qlk_abc123');
    expect(QuranLabService.parseKeyAsset(''), '');
    expect(QuranLabService.parseKeyAsset('{'), '');
    expect(QuranLabService.parseKeyAsset('{"other": "x"}'), '');
    expect(QuranLabService.parseKeyAsset('{"QURANLAB_KEY": 5}'), '');
    expect(QuranLabService.parseKeyAsset('نص عربي'), '');
    expect(QuranLabService.parseKeyAsset('short'), '');
  });

  test('الملف لو مش موجود التطبيق بيفضل شغال من غير مفتاح', () async {
    final key = await QuranLabService.loadBundledKey(bundle: _FakeBundle(null));
    expect(key, '');
    expect(QuranLabService.assetKey, '');
    expect(QuranLabService().hasKey, isFalse);
  });

  test('الملف لو موجود المفتاح بيتقرا منه وبيكفي المحرك', () async {
    final key = await QuranLabService.loadBundledKey(
      bundle: _FakeBundle('{"QURANLAB_KEY": "qlk_from_file"}'),
    );
    expect(key, 'qlk_from_file');
    expect(QuranLabService.assetKey, 'qlk_from_file');
    expect(QuranLabService().hasKey, isTrue);
  });

  test('مجلد المفتاح في الريبو ببلاسهولدر ومستثنى من git', () {
    expect(File('assets/secrets/.gitkeep').existsSync(), isTrue);

    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec.contains('assets/secrets/'), isTrue,
        reason: 'المجلد لازم يكون متسجّل في assets وإلا الملف مش هيدخل الحزمة');

    final ignore = File('.gitignore').readAsStringSync();
    expect(ignore.contains('assets/secrets/*'), isTrue);
    expect(ignore.contains('!assets/secrets/.gitkeep'), isTrue);
  });
}

/// حزمة وهمية للاختبار: بترمي زي rootBundle لو الملف مش موجود.
class _FakeBundle extends AssetBundle {
  _FakeBundle(this.contents);

  final String? contents;

  @override
  Future<ByteData> load(String key) async {
    if (contents == null) throw Exception('asset not found: $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(contents!)));
  }

  @override
  Future<String> loadString(String key, {bool cache = true}) async {
    if (contents == null) throw Exception('asset not found: $key');
    return contents!;
  }
}
