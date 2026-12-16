import 'dart:convert';
import 'dart:typed_data';

import '../raster/bitmap.dart';
import 'qr_ecc.dart';
import 'qr_reed_solomon.dart';
import 'qr_tables.dart';

/// A QR code symbol (ISO/IEC 18004, model 2) holding text in byte mode.
///
/// The text is encoded as UTF-8 bytes in the smallest version (1-40) that
/// fits at the chosen error correction level. Modern phone scanners read
/// UTF-8 byte-mode payloads, including Cyrillic text.
class QrCode {
  QrCode._(this.version, this.ecc, this._modules);

  /// Encodes [text] as UTF-8 bytes at error correction level [ecc], in the
  /// smallest version not below [minVersion] (default 1) that fits, and
  /// picks the mask with the lowest penalty score (ties go to the lowest
  /// mask number).
  ///
  /// Throws [ArgumentError] when [text] is empty, when its byte length is
  /// over the capacity of version 40 at [ecc], or when [minVersion] is not
  /// in 1-40.
  static QrCode encode(
    String text, {
    QrEcc ecc = QrEcc.medium,
    int? minVersion,
  }) {
    final builder = _Builder.forText(text, ecc, minVersion);
    var bestMask = 0;
    var bestPenalty = -1;
    for (var mask = 0; mask < 8; mask++) {
      final p = _penalty(builder.withMask(mask), builder.size);
      if (bestPenalty < 0 || p < bestPenalty) {
        bestPenalty = p;
        bestMask = mask;
      }
    }
    return QrCode._(builder.version, ecc, builder.withMask(bestMask));
  }

  /// Symbol version, 1-40.
  final int version;

  /// Error correction level the symbol was encoded at.
  final QrEcc ecc;

  final Uint8List _modules;

  /// Modules per side: `4 * version + 17`.
  int get size => version * 4 + 17;

  /// Whether the module at column [x], row [y] is dark; false when out of
  /// range.
  bool module(int x, int y) {
    if (x < 0 || y < 0 || x >= size || y >= size) return false;
    return _modules[y * size + x] != 0;
  }

  /// Renders the symbol as a bitmap: each module becomes [moduleSize] x
  /// [moduleSize] dots, dark modules are ink, and [quietZone] light modules
  /// surround the symbol on each side (scanners expect at least 4; less
  /// works when the paper around the code is blank).
  ///
  /// The bitmap is `(size + 2 * quietZone) * moduleSize` dots square.
  /// Throws [ArgumentError] when [moduleSize] is below 1 or [quietZone] is
  /// negative.
  Bitmap toBitmap({int moduleSize = 4, int quietZone = 4}) {
    if (moduleSize < 1) {
      throw ArgumentError.value(moduleSize, 'moduleSize', 'must be >= 1');
    }
    if (quietZone < 0) {
      throw ArgumentError.value(quietZone, 'quietZone', 'must be >= 0');
    }
    final side = (size + 2 * quietZone) * moduleSize;
    final out = Bitmap(side, side);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (!module(x, y)) continue;
        final px = (x + quietZone) * moduleSize;
        final py = (y + quietZone) * moduleSize;
        for (var dy = 0; dy < moduleSize; dy++) {
          for (var dx = 0; dx < moduleSize; dx++) {
            out.set(px + dx, py + dy);
          }
        }
      }
    }
    return out;
  }
}

/// Encodes [text] like [QrCode.encode] but with a forced [mask] (0-7).
/// Internal: for tests and verification, not exported.
QrCode qrEncodeWithMask(String text, QrEcc ecc, int mask, {int? minVersion}) {
  if (mask < 0 || mask > 7) {
    throw ArgumentError.value(mask, 'mask', 'must be in 0-7');
  }
  final builder = _Builder.forText(text, ecc, minVersion);
  return QrCode._(builder.version, ecc, builder.withMask(mask));
}

/// The mask penalty score of [code] (the four ISO/IEC 18004 rules).
/// Internal: for tests, not exported.
int qrPenalty(QrCode code) => _penalty(code._modules, code.size);

/// Splits [data] (the data codewords of a [version] symbol at [ecc]) into
/// blocks, appends Reed-Solomon codewords and interleaves data then error
/// correction codewords. Internal: for tests, not exported.
///
/// Throws [StateError] when [data] does not have exactly the table's number
/// of data codewords.
List<int> qrAddErrorCorrection(int version, QrEcc ecc, List<int> data) {
  final dataTotal = qrDataCodewords(version, ecc);
  if (data.length != dataTotal) {
    throw StateError(
      'Version $version at ${ecc.name} takes $dataTotal data codewords, '
      'got ${data.length}',
    );
  }
  final numBlocks = qrBlockCount(version, ecc);
  final ecLen = qrEcPerBlock(version, ecc);
  // Blocks hold shortData codewords; the last dataTotal % numBlocks hold one
  // more.
  final shortData = dataTotal ~/ numBlocks;
  final numShort = numBlocks - dataTotal % numBlocks;
  final rs = QrReedSolomon(ecLen);
  final dataBlocks = <List<int>>[];
  final ecBlocks = <List<int>>[];
  var k = 0;
  for (var i = 0; i < numBlocks; i++) {
    final len = shortData + (i < numShort ? 0 : 1);
    final block = data.sublist(k, k + len);
    k += len;
    dataBlocks.add(block);
    ecBlocks.add(rs.remainder(block));
  }
  final out = <int>[];
  for (var i = 0; i <= shortData; i++) {
    for (final b in dataBlocks) {
      if (i < b.length) out.add(b[i]);
    }
  }
  for (var i = 0; i < ecLen; i++) {
    for (final b in ecBlocks) {
      out.add(b[i]);
    }
  }
  return out;
}

/// Holds the unmasked symbol (function patterns and data) of one encoding.
class _Builder {
  _Builder(this.version, this.ecc, List<int> data)
    : size = version * 4 + 17,
      _base = Uint8List((version * 4 + 17) * (version * 4 + 17)),
      _function = Uint8List((version * 4 + 17) * (version * 4 + 17)) {
    _drawFunctionPatterns();
    _placeData(qrAddErrorCorrection(version, ecc, data));
  }

  factory _Builder.forText(String text, QrEcc ecc, int? minVersion) {
    if (minVersion != null && (minVersion < 1 || minVersion > 40)) {
      throw ArgumentError.value(minVersion, 'minVersion', 'must be in 1-40');
    }
    final bytes = utf8.encode(text);
    if (bytes.isEmpty) {
      throw ArgumentError.value(text, 'text', 'must not be empty');
    }
    for (var v = minVersion ?? 1; v <= 40; v++) {
      if (bytes.length <= _byteCapacity(v, ecc)) {
        return _Builder(v, ecc, _encodeData(bytes, v, ecc));
      }
    }
    final max = _byteCapacity(40, ecc);
    throw ArgumentError(
      'Text is ${bytes.length} UTF-8 bytes; a QR code at ${ecc.name} error '
      'correction holds at most $max bytes',
    );
  }

  final int version;
  final QrEcc ecc;
  final int size;
  final Uint8List _base;
  final Uint8List _function;

  static int _countBits(int version) => version < 10 ? 8 : 16;

  static int _byteCapacity(int version, QrEcc ecc) =>
      (qrDataCodewords(version, ecc) * 8 - 4 - _countBits(version)) ~/ 8;

  /// Mode indicator, count, bytes, terminator, bit padding and pad bytes.
  static List<int> _encodeData(List<int> bytes, int version, QrEcc ecc) {
    final capacityBits = qrDataCodewords(version, ecc) * 8;
    final bits = _BitBuffer()
      ..append(0x4, 4)
      ..append(bytes.length, _countBits(version));
    for (final b in bytes) {
      bits.append(b, 8);
    }
    final terminator = capacityBits - bits.length;
    bits.append(0, terminator < 4 ? terminator : 4);
    bits.append(0, (8 - bits.length % 8) % 8);
    final out = bits.toBytes();
    for (var pad = 0xEC; out.length < capacityBits ~/ 8; pad ^= 0xEC ^ 0x11) {
      out.add(pad);
    }
    return out;
  }

  void _set(int x, int y, bool dark) {
    _base[y * size + x] = dark ? 1 : 0;
    _function[y * size + x] = 1;
  }

  void _drawFunctionPatterns() {
    for (var i = 0; i < size; i++) {
      _set(6, i, i.isEven);
      _set(i, 6, i.isEven);
    }
    _drawFinder(3, 3);
    _drawFinder(size - 4, 3);
    _drawFinder(3, size - 4);
    final align = qrAlignmentPositions(version);
    final n = align.length;
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        final corner =
            (i == 0 && j == 0) ||
            (i == 0 && j == n - 1) ||
            (i == n - 1 && j == 0);
        if (!corner) _drawAlignment(align[i], align[j]);
      }
    }
    _reserveFormat();
    _drawVersion();
  }

  /// Finder centred at ([cx], [cy]) with its light separator.
  void _drawFinder(int cx, int cy) {
    for (var dy = -4; dy <= 4; dy++) {
      for (var dx = -4; dx <= 4; dx++) {
        final x = cx + dx, y = cy + dy;
        if (x < 0 || y < 0 || x >= size || y >= size) continue;
        final d = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
        _set(x, y, d != 2 && d != 4);
      }
    }
  }

  void _drawAlignment(int cx, int cy) {
    for (var dy = -2; dy <= 2; dy++) {
      for (var dx = -2; dx <= 2; dx++) {
        final d = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
        _set(cx + dx, cy + dy, d != 1);
      }
    }
  }

  /// 15 format bits: ecc level and [mask], BCH(15,5), XOR 0x5412.
  static int _formatBits(QrEcc ecc, int mask) {
    const levelBits = [1, 0, 3, 2]; // L, M, Q, H
    final d = levelBits[ecc.index] << 3 | mask;
    var rem = d;
    for (var i = 0; i < 10; i++) {
      rem = (rem << 1) ^ ((rem >> 9) * 0x537);
    }
    return (d << 10 | rem) ^ 0x5412;
  }

  /// Calls [put] with the column, row and bit index (0 = least significant)
  /// of every module of the two format information copies.
  void _forEachFormatModule(void Function(int x, int y, int bit) put) {
    // Copy around the top-left finder.
    for (var i = 0; i <= 5; i++) {
      put(8, i, i);
    }
    put(8, 7, 6);
    put(8, 8, 7);
    put(7, 8, 8);
    for (var i = 9; i < 15; i++) {
      put(14 - i, 8, i);
    }
    // Copy split between the other two finders.
    for (var i = 0; i < 8; i++) {
      put(size - 1 - i, 8, i);
    }
    for (var i = 8; i < 15; i++) {
      put(8, size - 15 + i, i);
    }
  }

  /// Marks the format areas and the dark module as function modules, with
  /// placeholder bits (the real bits are written per mask by
  /// [_writeFormat]).
  void _reserveFormat() {
    final bits = _formatBits(ecc, 0);
    _forEachFormatModule((x, y, i) => _set(x, y, (bits >> i) & 1 != 0));
    _set(8, size - 8, true);
  }

  /// Writes the format bits for [mask] and the dark module into [target], a
  /// copy of the module grid.
  void _writeFormat(int mask, Uint8List target) {
    final bits = _formatBits(ecc, mask);
    _forEachFormatModule((x, y, i) => target[y * size + x] = (bits >> i) & 1);
    target[(size - 8) * size + 8] = 1;
  }

  /// 18 version bits (versions 7+): BCH(18,6) with generator 0x1F25.
  void _drawVersion() {
    if (version < 7) return;
    var rem = version;
    for (var i = 0; i < 12; i++) {
      rem = (rem << 1) ^ ((rem >> 11) * 0x1F25);
    }
    final bits = version << 12 | rem;
    for (var i = 0; i < 18; i++) {
      final dark = (bits >> i) & 1 != 0;
      final a = size - 11 + i % 3, b = i ~/ 3;
      _set(a, b, dark);
      _set(b, a, dark);
    }
  }

  /// Zigzag placement of [codewords], skipping function modules; remainder
  /// bits stay light.
  void _placeData(List<int> codewords) {
    var i = 0;
    final totalBits = codewords.length * 8;
    for (var right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      final upward = ((right + 1) & 2) == 0;
      for (var vert = 0; vert < size; vert++) {
        final y = upward ? size - 1 - vert : vert;
        for (var j = 0; j < 2; j++) {
          final x = right - j;
          if (_function[y * size + x] != 0) continue;
          if (i < totalBits) {
            _base[y * size + x] = (codewords[i >> 3] >> (7 - (i & 7))) & 1;
            i++;
          }
        }
      }
    }
  }

  /// The final symbol with [mask] applied to data modules and the matching
  /// format information.
  Uint8List withMask(int mask) {
    final out = Uint8List.fromList(_base);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        if (_function[y * size + x] != 0) continue;
        if (_maskBit(mask, x, y)) out[y * size + x] ^= 1;
      }
    }
    _writeFormat(mask, out);
    return out;
  }

  /// Mask condition; [x] is the column (j), [y] the row (i).
  static bool _maskBit(int mask, int x, int y) => switch (mask) {
    0 => (x + y) % 2 == 0,
    1 => y % 2 == 0,
    2 => x % 3 == 0,
    3 => (x + y) % 3 == 0,
    4 => (y ~/ 2 + x ~/ 3) % 2 == 0,
    5 => (x * y) % 2 + (x * y) % 3 == 0,
    6 => ((x * y) % 2 + (x * y) % 3) % 2 == 0,
    _ => ((x + y) % 2 + (x * y) % 3) % 2 == 0,
  };
}

/// Penalty score of a masked symbol (rules N1-N4 of ISO/IEC 18004).
int _penalty(Uint8List m, int size) {
  var score = 0;
  // N1 (runs of 5+ same colour) and N3 (1:1:3:1:1 finder-like pattern with
  // four light modules on one side; outside the symbol counts as light),
  // over rows then columns.
  for (var pass = 0; pass < 2; pass++) {
    for (var a = 0; a < size; a++) {
      int at(int b) {
        if (b < 0 || b >= size) return 0;
        return pass == 0 ? m[a * size + b] : m[b * size + a];
      }

      var run = 1;
      for (var b = 1; b <= size; b++) {
        if (b < size && at(b) == at(b - 1)) {
          run++;
        } else {
          if (run >= 5) score += 3 + run - 5;
          run = 1;
        }
      }
      // N3 reading: a dark-light-dark-dark-dark-light-dark run (1:1:3:1:1)
      // costs 40 for each side that has four light modules next to it, so
      // light on both sides counts 80; the symbol edge counts as light.
      for (var b = 0; b + 7 <= size; b++) {
        if (at(b) == 1 &&
            at(b + 1) == 0 &&
            at(b + 2) == 1 &&
            at(b + 3) == 1 &&
            at(b + 4) == 1 &&
            at(b + 5) == 0 &&
            at(b + 6) == 1) {
          final before = at(b - 1) + at(b - 2) + at(b - 3) + at(b - 4) == 0;
          final after = at(b + 7) + at(b + 8) + at(b + 9) + at(b + 10) == 0;
          if (before) score += 40;
          if (after) score += 40;
        }
      }
    }
  }
  // N2: 2x2 blocks of one colour.
  for (var y = 0; y + 1 < size; y++) {
    for (var x = 0; x + 1 < size; x++) {
      final c = m[y * size + x];
      if (c == m[y * size + x + 1] &&
          c == m[(y + 1) * size + x] &&
          c == m[(y + 1) * size + x + 1]) {
        score += 3;
      }
    }
  }
  // N4: dark share away from 50 percent, 10 points per full 5 percent.
  var dark = 0;
  for (final v in m) {
    dark += v;
  }
  final total = size * size;
  score += (dark * 20 - total * 10).abs() ~/ total * 10;
  return score;
}

/// Big-endian bit accumulator.
class _BitBuffer {
  final List<int> _bits = [];

  int get length => _bits.length;

  void append(int value, int count) {
    for (var i = count - 1; i >= 0; i--) {
      _bits.add((value >> i) & 1);
    }
  }

  List<int> toBytes() {
    final out = <int>[];
    for (var i = 0; i < _bits.length; i += 8) {
      var b = 0;
      for (var j = 0; j < 8; j++) {
        b = b << 1 | _bits[i + j];
      }
      out.add(b);
    }
    return out;
  }
}
