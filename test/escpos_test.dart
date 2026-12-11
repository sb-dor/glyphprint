import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

void main() {
  test('constants', () {
    expect(EscPos.initialize, [0x1B, 0x40]);
    expect(EscPos.cancelChineseMode, [0x1C, 0x2E]);
    expect(EscPos.cut, [0x1D, 0x56, 0x42, 0x00]);
  });

  test('constants cannot be mutated', () {
    expect(() => EscPos.initialize[0] = 0, throwsUnsupportedError);
    expect(() => EscPos.cancelChineseMode[0] = 0, throwsUnsupportedError);
    expect(() => EscPos.cut[0] = 0, throwsUnsupportedError);
    expect(EscPos.initialize, [0x1B, 0x40]);
  });

  test('single band header and length', () {
    final out = EscPos.rasterBands(Bitmap(16, 2));
    expect(out.sublist(0, 8), [0x1D, 0x76, 0x30, 0x00, 2, 0, 2, 0]);
    expect(out.length, 8 + 4);
  });

  test('300 rows split into 128, 128, 44', () {
    final out = EscPos.rasterBands(Bitmap(16, 300), bandRows: 128);
    final heights = <int>[];
    var i = 0;
    while (i < out.length) {
      expect(out.sublist(i, i + 4), [0x1D, 0x76, 0x30, 0x00]);
      final xb = out[i + 4] | (out[i + 5] << 8);
      final y = out[i + 6] | (out[i + 7] << 8);
      expect(xb, 2);
      heights.add(y);
      i += 8 + xb * y;
    }
    expect(heights, [128, 128, 44]);
    expect(i, out.length);
  });

  test('zero-height bitmap emits nothing', () {
    expect(EscPos.rasterBands(Bitmap(16, 0)), isEmpty);
  });

  test('invalid bandRows throws', () {
    expect(
      () => EscPos.rasterBands(Bitmap(8, 1), bandRows: 0),
      throwsArgumentError,
    );
    expect(
      () => EscPos.rasterBands(Bitmap(8, 1), bandRows: 256),
      throwsArgumentError,
    );
  });

  test('feed clamps', () {
    expect(EscPos.feed(300), [0x1B, 0x64, 0xFF]);
    expect(EscPos.feed(-3), [0x1B, 0x64, 0x00]);
    expect(EscPos.feed(5), [0x1B, 0x64, 0x05]);
  });
}
