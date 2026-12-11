import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/core/constants/app_info.dart';

/// رقم الإصدار اللي بيتعرض تحت في الإعدادات كان مكتوب بالإيد وفضل 1.0.0
/// بعد ما النسخة بقت 2.0.0. الاختبار ده بيمنع إنه يغلط تاني.
void main() {
  test('ثابت النسخة مطابق لـ pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.trimLeft().startsWith('version:'));
    final version = line.split(':')[1].trim();
    expect('${AppInfo.version}+${AppInfo.build}', version,
        reason: 'حدّث AppInfo في lib/core/constants/app_info.dart');
  });
}
