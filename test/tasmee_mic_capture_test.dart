import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ghiras/features/quran/tasmee/mic_capture.dart';

void main() {
  test('PCM 16-bit little endian بيتحول لـfloat صح', () {
    final bytes = Uint8List(6);
    final data = ByteData.sublistView(bytes);
    data.setInt16(0, 0, Endian.little);
    data.setInt16(2, 16384, Endian.little);
    data.setInt16(4, -32768, Endian.little);
    final f = pcm16ToFloat(bytes);
    expect(f.length, 3);
    expect(f[0], 0);
    expect(f[1], closeTo(0.5, 1e-6));
    expect(f[2], -1);
  });

  test('بايت مفرد ما بيكسرش', () {
    expect(pcm16ToFloat(Uint8List.fromList([1])).length, 0);
  });

  test('RMS: سكوت = صفر، وإشارة كاملة = 1', () {
    expect(rmsOf(Float32List.fromList([0, 0, 0])), 0);
    expect(rmsOf(Float32List.fromList([1, -1, 1, -1])), closeTo(1, 1e-6));
  });
}
