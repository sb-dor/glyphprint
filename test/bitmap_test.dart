import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

void main() {
  test('toPacked is row-major, MSB-left, padded per row', () {
    final b = Bitmap(10, 2)
      ..set(0, 0)
      ..set(9, 1);
    expect(b.toPacked(), [0x80, 0x00, 0x00, 0x40]);
  });

  test('toDebugString', () {
    final b = Bitmap(3, 2)..set(1, 0);
    expect(b.toDebugString(), '.#.\n...');
  });

  test('scaled(2) duplicates columns and rows', () {
    final b = Bitmap(2, 1)..set(0, 0);
    final s = b.scaled(2);
    expect(s.width, 4);
    expect(s.height, 2);
    expect(s.toDebugString(), '##..\n##..');
  });

  test('rows copies only the requested rows', () {
    final b = Bitmap(2, 3)
      ..set(0, 0)
      ..set(1, 1)
      ..set(0, 2);
    final r = b.rows(1, 1);
    expect(r.height, 1);
    expect(r.toDebugString(), '.#');
  });

  test('blit clips at the right edge without throwing', () {
    final dst = Bitmap(4, 1);
    final src = Bitmap(3, 1)
      ..set(0, 0)
      ..set(1, 0)
      ..set(2, 0);
    dst.blit(src, 2, 0);
    expect(dst.toDebugString(), '..##');
    dst.blit(src, -1, 5);
    expect(dst.toDebugString(), '..##');
  });

  test('out-of-range pixel is false and set is ignored', () {
    final b = Bitmap(2, 2);
    expect(b.pixel(-1, 0), isFalse);
    expect(b.pixel(2, 0), isFalse);
    b.set(5, 5);
    b.set(0, 0);
    b.set(0, 0, on: false);
    expect(b.pixel(0, 0), isFalse);
  });
}
