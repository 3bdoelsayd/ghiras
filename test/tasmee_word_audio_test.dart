import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';

/// صوت الكلمة الغلط لازم يكون للكلمة نفسها اللي اتعلم عليها بالأحمر، مش اللي
/// بعدها. البقرة 2:3: الَّذِينَ(1) يُؤْمِنُونَ(2) بِالْغَيْبِ(3) ...
void main() {
  test('صوت الكلمة الغلط بيطابق رقمها في الآية', () {
    final tasmee = TasmeeController(2);
    String urlOf(int ayah, int wordIndex, String text) =>
        tasmee.wordAudioUrl(TasmeeWord(2, ayah, wordIndex, false, 'ن', text: text));

    expect(urlOf(3, 3, 'بِالْغَيْبِ'), endsWith('/002_003_003.mp3'));
    expect(urlOf(3, 1, 'الَّذِينَ'), endsWith('/002_003_001.mp3'));
    expect(urlOf(3, 8, 'يُنفِقُونَ'), endsWith('/002_003_008.mp3'));
    // مش رقم الكلمة اللي بعدها.
    expect(urlOf(3, 3, 'بِالْغَيْبِ'), isNot(endsWith('/002_003_004.mp3')));
  });

  test('ترقيم الملفات بيبدأ من 1 زي المصحف', () {
    final tasmee = TasmeeController(2);
    final url = tasmee.wordAudioUrl(
        TasmeeWord(1, 1, 1, false, 'بسم', text: 'بِسْمِ'));
    expect(url, endsWith('/001_001_001.mp3'));
  });
}
