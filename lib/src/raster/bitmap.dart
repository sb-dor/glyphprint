import 'dart:typed_data';

/// A mutable 1-bit-per-dot bitmap stored as packed bits.
///
/// Rows are padded to whole bytes; the most significant bit of each byte is
/// the leftmost dot. A set bit means a black dot.
class Bitmap {
  /// Creates an all-white bitmap of [width] x [height] dots.
  Bitmap(this.width, this.height)
    : _stride = (width + 7) ~/ 8,
      _data = Uint8List(((width + 7) ~/ 8) * height) {
    if (width < 0 || height < 0) {
      throw ArgumentError('Bitmap size must be non-negative');
    }
  }

  /// Width in dots.
  final int width;

  /// Height in dots.
  final int height;

  final int _stride;
  final Uint8List _data;

  bool _inRange(int x, int y) => x >= 0 && y >= 0 && x < width && y < height;

  /// Whether the dot at ([x], [y]) is black; false when out of range.
  bool pixel(int x, int y) {
    if (!_inRange(x, y)) return false;
    return (_data[y * _stride + (x >> 3)] & (0x80 >> (x & 7))) != 0;
  }

  /// Sets the dot at ([x], [y]) black or white; ignored when out of range.
  void set(int x, int y, {bool on = true}) {
    if (!_inRange(x, y)) return;
    final i = y * _stride + (x >> 3);
    final mask = 0x80 >> (x & 7);
    if (on) {
      _data[i] |= mask;
    } else {
      _data[i] &= ~mask & 0xFF;
    }
  }

  /// Copies the black dots of [src] onto this bitmap with its top-left corner
  /// at ([x], [y]). White dots in [src] leave this bitmap unchanged. Anything
  /// falling outside this bitmap is clipped.
  void blit(Bitmap src, int x, int y) {
    for (var sy = 0; sy < src.height; sy++) {
      final dy = y + sy;
      if (dy < 0 || dy >= height) continue;
      for (var sx = 0; sx < src.width; sx++) {
        final dx = x + sx;
        if (dx < 0 || dx >= width) continue;
        if (src.pixel(sx, sy)) set(dx, dy);
      }
    }
  }

  /// Returns a copy enlarged by an integer [factor] in both directions.
  Bitmap scaled(int factor) {
    if (factor < 1) throw ArgumentError.value(factor, 'factor', 'must be >= 1');
    final out = Bitmap(width * factor, height * factor);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (!pixel(x, y)) continue;
        for (var dy = 0; dy < factor; dy++) {
          for (var dx = 0; dx < factor; dx++) {
            out.set(x * factor + dx, y * factor + dy);
          }
        }
      }
    }
    return out;
  }

  /// Returns a copy of [count] rows starting at row [start]. The range is
  /// clipped to this bitmap.
  Bitmap rows(int start, int count) {
    final from = start < 0 ? 0 : start;
    final to = (start + count) > height ? height : start + count;
    final n = to > from ? to - from : 0;
    final out = Bitmap(width, n);
    out._data.setRange(0, n * _stride, _data, from * _stride);
    return out;
  }

  /// Packed bytes, row-major, MSB-left, each row padded to
  /// `(width + 7) ~/ 8` bytes, 1 = black. Returns a copy.
  Uint8List toPacked() => Uint8List.fromList(_data);

  /// Renders the bitmap as text, one line per row, for debugging and tests.
  String toDebugString({String on = '#', String off = '.'}) {
    final sb = StringBuffer();
    for (var y = 0; y < height; y++) {
      if (y > 0) sb.write('\n');
      for (var x = 0; x < width; x++) {
        sb.write(pixel(x, y) ? on : off);
      }
    }
    return sb.toString();
  }
}
