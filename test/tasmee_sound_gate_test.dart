import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/logic/tasmee_controller.dart';
import 'package:quranlab_tajweedformer/quranlab_tajweedformer.dart';

/// بوابة السكوت المحلية: بتتحسب من إطارات الموديل (نسبة إطارات الفراغ)،
/// مش من علم speech بتاع المحرك.
List<TajweedFrame> frames({required int count, required int blanks}) => [
      for (var i = 0; i < count; i++)
        TajweedFrame(
          index: i,
          top: i < blanks ? 0 : 7,
          topLogProb: -0.1,
          runnerUp: 0,
          runnerUpLogProb: -2.0,
          margin: 1.9,
        ),
    ];

void main() {
  test('سكوت كامل: مفيش صوت', () {
    expect(
      chunkHasSound(frames: frames(count: 8, blanks: 8), firstFrame: 0, frameCount: 8),
      isFalse,
    );
  });

  test('كلام: فيه صوت', () {
    expect(
      chunkHasSound(frames: frames(count: 8, blanks: 2), firstFrame: 0, frameCount: 8),
      isTrue,
    );
  });

  test('بينزل تحت ٩٠٪ فراغ = صوت', () {
    expect(
      chunkHasSound(frames: frames(count: 10, blanks: 8), firstFrame: 0, frameCount: 10),
      isTrue,
    );
    expect(
      chunkHasSound(frames: frames(count: 10, blanks: 9), firstFrame: 0, frameCount: 10),
      isFalse,
    );
  });

  test('نافذة الجزء بتتحسب صح مش التراكمي', () {
    // أول ٨ إطارات فراغ، اللي بعدهم كلام: الجزء التاني لازم يطلع فيه صوت.
    final f = [
      ...frames(count: 8, blanks: 8),
      for (var i = 8; i < 16; i++)
        TajweedFrame(
          index: i,
          top: 5,
          topLogProb: -0.1,
          runnerUp: 0,
          runnerUpLogProb: -2.0,
          margin: 1.9,
        ),
    ];
    expect(chunkHasSound(frames: f, firstFrame: 0, frameCount: 8), isFalse);
    expect(chunkHasSound(frames: f, firstFrame: 8, frameCount: 8), isTrue);
  });

  test('مفيش إطارات: بنسيب القرار لعلم المحرك', () {
    expect(chunkHasSound(frames: const [], firstFrame: 0, frameCount: 8), isTrue);
  });
}
