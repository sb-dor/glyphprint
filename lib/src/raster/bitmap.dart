import 'dart:typed_data';

/// A mutable 1-bit-per-dot bitmap stored as packed bits.
///
/// Rows are padded to whole bytes; the most significant bit of each byte is
/// the leftmost dot. A set bit means a black dot.
class Bitmap {
  // Tolerance for exact 50 percent coverage under floating point.
  static const double _eps = 1e-9;

  /// Creates an all-white bitmap of [width] x [height] dots.
  Bitmap(this.width, this.height)
    : _stride = (width + 7) ~/ 8,
      _data = Uint8List(((width + 7) ~/ 8) * height) {
    if (width < 0 || height < 0) {
      throw ArgumentError('Bitmap size must be non-negative');
    }
  }

  /// Builds a 1-bit bitmap from decoded 8-bit straight-alpha RGBA pixels
  /// ([rgba] is row-major, 4 bytes per pixel).
  ///
  /// Transparent pixels count as white (the image is composited over white).
  /// When [maxWidth] is smaller than [width] the gray values are
  /// area-averaged down first (aspect kept, height rounded, at least one
  /// row), then reduced to 1 bit: with [dither] by Floyd-Steinberg error
  /// diffusion, otherwise a pixel is ink when its gray is below [threshold].
  /// Lines and dots thinner than the downscale ratio can fade or vanish.
  /// The working buffer takes 8 bytes per source pixel, so decode big
  /// images at a reduced size where you can and always pass [maxWidth].
  ///
  /// Throws [ArgumentError] for a negative size, a buffer of the wrong
  /// length or a [maxWidth] below 1. A zero width or height gives an empty
  /// bitmap of that size.
  factory Bitmap.fromRgba(
    int width,
    int height,
    Uint8List rgba, {
    int? maxWidth,
    int threshold = 128,
    bool dither = true,
  }) {
    _checkSource(width, height, rgba.length, 4, maxWidth);
    final gray = Float64List(width * height);
    for (var i = 0; i < gray.length; i++) {
      final a = rgba[i * 4 + 3] / 255.0;
      final l =
          0.299 * rgba[i * 4] +
          0.587 * rgba[i * 4 + 1] +
          0.114 * rgba[i * 4 + 2];
      gray[i] = l * a + 255.0 * (1 - a);
    }
    return _fromGray(width, height, gray, maxWidth, threshold, dither);
  }

  /// Builds a 1-bit bitmap from decoded 8-bit gray pixels ([luma] is
  /// row-major, 0 = black = ink). Options and errors are as for
  /// [Bitmap.fromRgba]. As there, features thinner than the downscale ratio
  /// can fade or vanish, and the working buffer takes 8 bytes per source
  /// pixel, so pass [maxWidth] for big images.
  factory Bitmap.fromLuma(
    int width,
    int height,
    Uint8List luma, {
    int? maxWidth,
    int threshold = 128,
    bool dither = true,
  }) {
    _checkSource(width, height, luma.length, 1, maxWidth);
    final gray = Float64List(width * height);
    for (var i = 0; i < gray.length; i++) {
      gray[i] = luma[i].toDouble();
    }
    return _fromGray(width, height, gray, maxWidth, threshold, dither);
  }

  static void _checkSource(
    int width,
    int height,
    int length,
    int bytesPerPixel,
    int? maxWidth,
  ) {
    if (width < 0 || height < 0) {
      throw ArgumentError('Image size must be non-negative');
    }
    if (length != width * height * bytesPerPixel) {
      throw ArgumentError(
        'Expected ${width * height * bytesPerPixel} bytes for a '
        '${width}x$height image, got $length',
      );
    }
    if (maxWidth != null && maxWidth < 1) {
      throw ArgumentError.value(maxWidth, 'maxWidth', 'must be >= 1');
    }
  }

  static Bitmap _fromGray(
    int width,
    int height,
    Float64List gray,
    int? maxWidth,
    int threshold,
    bool dither,
  ) {
    if (width == 0 || height == 0) return Bitmap(width, height);
    var w = width, h = height;
    var g = gray;
    if (maxWidth != null && maxWidth < width) {
      w = maxWidth;
      h = _scaledHeight(width, height, w);
      g = _areaAverage(gray, width, height, w, h);
    }
    final out = Bitmap(w, h);
    if (!dither) {
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          if (g[y * w + x] < threshold) out.set(x, y);
        }
      }
      return out;
    }
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final old = g[y * w + x].clamp(0.0, 255.0);
        final ink = old < threshold;
        final err = old - (ink ? 0.0 : 255.0);
        if (ink) out.set(x, y);
        if (x + 1 < w) g[y * w + x + 1] += err * 7 / 16;
        if (y + 1 < h) {
          if (x > 0) g[(y + 1) * w + x - 1] += err * 3 / 16;
          g[(y + 1) * w + x] += err * 5 / 16;
          if (x + 1 < w) g[(y + 1) * w + x + 1] += err * 1 / 16;
        }
      }
    }
    return out;
  }

  static int _scaledHeight(int width, int height, int target) {
    final h = (height * target / width).round();
    return h < 1 ? 1 : h;
  }

  /// Box-filter downscale with exact fractional coverage: every source
  /// pixel contributes to some target pixel, so no row or column is lost.
  static Float64List _areaAverage(
    Float64List src,
    int sw,
    int sh,
    int tw,
    int th,
  ) {
    final out = Float64List(tw * th);
    final fx = sw / tw, fy = sh / th;
    for (var ty = 0; ty < th; ty++) {
      final y0 = ty * fy, y1 = (ty + 1) * fy;
      final sy0 = y0.floor(), sy1 = (y1 - _eps).ceil().clamp(sy0 + 1, sh);
      for (var tx = 0; tx < tw; tx++) {
        final x0 = tx * fx, x1 = (tx + 1) * fx;
        final sx0 = x0.floor(), sx1 = (x1 - _eps).ceil().clamp(sx0 + 1, sw);
        var sum = 0.0, area = 0.0;
        for (var sy = sy0; sy < sy1; sy++) {
          final wy = (sy + 1 < y1 ? sy + 1 : y1) - (sy > y0 ? sy : y0);
          if (wy <= 0) continue;
          for (var sx = sx0; sx < sx1; sx++) {
            final wx = (sx + 1 < x1 ? sx + 1 : x1) - (sx > x0 ? sx : x0);
            if (wx <= 0) continue;
            sum += src[sy * sw + sx] * wx * wy;
            area += wx * wy;
          }
        }
        out[ty * tw + tx] = area > 0 ? sum / area : 255.0;
      }
    }
    return out;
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

  /// Returns a copy scaled down to [width] dots wide by area averaging
  /// (aspect kept, height rounded, at least one row). A target dot is ink
  /// when at least half of the source area it covers is ink, so lines
  /// thinner than the downscale ratio can fade or vanish. The working buffer
  /// takes 8 bytes per source dot.
  ///
  /// When [width] is not smaller than [this.width] an equal copy is
  /// returned. Throws [ArgumentError] when [width] is below 1.
  Bitmap scaledToWidth(int width) {
    if (width < 1) throw ArgumentError.value(width, 'width', 'must be >= 1');
    if (width >= this.width || height == 0) return rows(0, height);
    final h = _scaledHeight(this.width, height, width);
    final coverage = Float64List(this.width * height);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < this.width; x++) {
        if (pixel(x, y)) coverage[y * this.width + x] = 1.0;
      }
    }
    final avg = _areaAverage(coverage, this.width, height, width, h);
    final out = Bitmap(width, h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < width; x++) {
        if (avg[y * width + x] >= 0.5 - _eps) out.set(x, y);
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
