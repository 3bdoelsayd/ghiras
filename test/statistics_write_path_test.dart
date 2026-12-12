import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:ghiras/features/khatmah/logic/khatmah_controller.dart';

/// مسار الكتابة: الختمة اللي بتتعمل لازم توصل للصندوق اللي الإحصائيات بتقراه،
/// والتقدم بيتسجل بالزرار اليدوي بس.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Hive.init(Directory.systemTemp.createTempSync('khatmah_write').path);
    await Hive.openBox('settings');
    await Hive.openBox('khatmah_box');
  });

  setUp(() async {
    await Hive.box('khatmah_box').clear();
  });

  test('ختمة اتعملت قبل ما onInit يخلص بتتسجل في الصندوق', () async {
    // ده كان العطل: addKhatmah كانت بتحفظ على _khatmahBox اللي بيتظبط في
    // onInit (اللي بيستنى openBox)، فالحفظ كان بيرمي LateInitializationError
    // والختمة ما كانتش بتوصل للصندوق خالص.
    final controller = KhatmahController();
    controller.onInit(); // مش بنستناها، زي ما بيحصل في الشاشة
    controller.addKhatmah('ختمة جديدة', 30);

    await Future<void>.delayed(const Duration(milliseconds: 150));
    final saved = Hive.box('khatmah_box').get('khatmat_list') as List?;
    expect(saved, isNotNull);
    expect(saved!.length, 1);
    expect((saved.first as Map)['title'], 'ختمة جديدة');
  });

  test('الصفحة بتتسجل والتقدم ما بيرجعش لورا', () async {
    final controller = KhatmahController();
    controller.onInit();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    controller.addKhatmah('ختمة جديدة', 30);
    final id = controller.khatmat.first.id;

    controller.updateProgress(id, 5);
    controller.updateProgress(id, 6);
    controller.updateProgress(id, 3); // رجع لصفحة قديمة
    await Future<void>.delayed(const Duration(milliseconds: 100));

    final list = Hive.box('khatmah_box').get('khatmat_list') as List;
    final saved = Map<String, dynamic>.from(list.first as Map);
    expect((saved['readPages'] as List).cast<int>(), containsAll(<int>[5, 6, 3]));
    expect(saved['lastReadPage'], 6);
  });
}
