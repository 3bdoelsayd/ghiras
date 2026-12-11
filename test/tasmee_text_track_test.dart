import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/tasmee/tasmee_text_track.dart';

/// شكوى ١١ ديسمبر: «بقول أي كلام وبيكتب الآية اللي تحت». الموضع بقى من النص
/// المتصل: لازم مدى متصل من كلمات الصفحة موجود في النص بالترتيب، وبفارق
/// واضح عن أي موضع تاني.
void main() {
  const page = [
    'لمن', 'الملك', 'يومئذ', 'الحق', 'للرحمن', 'وكان', 'يوم', 'على', 'الكافرين',
    'عسيرا', 'ويوم', 'يعض', 'الظالم', 'على', 'يديه', 'يقول', 'يليتني', 'اتخذت',
    'مع', 'الرسول', 'سبيلا',
  ];

  test('النص المتصل بيرجّع المدى الصح', () {
    final t = trackTranscript(
      pageWords: page,
      transcript: 'يقوليلتيتنياتخذتمعالرسولسبيلا',
    );
    expect(t, isNotNull);
    expect(t!.confident, isTrue, reason: '$t');
    expect(t.startWord, greaterThanOrEqualTo(14));
    expect(t.endWord, 20);
  });

  test('كلام عادي ما بيطلعش مدى واضح', () {
    final t = trackTranscript(
      pageWords: page,
      transcript: 'اهلاوسهلابكعاملايهالنهاردةوبكرةكمان',
    );
    expect(t == null || !t.confident, isTrue, reason: '$t');
  });

  test('كلمة واحدة متطابقة مش دليل', () {
    final t = trackTranscript(pageWords: page, transcript: 'الملك');
    expect(t == null || !t.confident, isTrue, reason: '$t');
  });

  test('المدى لازم يكون بالترتيب', () {
    final t = trackTranscript(
      pageWords: page,
      transcript: 'سبيلاالرسولمعاتخذتيليتني',
    );
    expect(t == null || !t.confident, isTrue, reason: '$t');
  });

  test('كلمتين مطابقتين مش كفاية (البسملة)', () {
    final t = trackTranscript(
      pageWords: const ['بسم', 'الله', 'الرحمن', 'الرحيم', 'تبارك', 'الذي'],
      transcript: 'بسماللهالرحمنالرحيم',
    );
    expect(t == null || !t.confident, isTrue, reason: '$t');
  });
}
