// Reed-Solomon error correction over GF(256) with the QR field polynomial
// x^8 + x^4 + x^3 + x^2 + 1 (0x11D), per ISO/IEC 18004.
import 'dart:typed_data';

final Uint8List _exp = _buildExp();
final Uint8List _log = _buildLog();

Uint8List _buildExp() {
  final t = Uint8List(512);
  var x = 1;
  for (var i = 0; i < 255; i++) {
    t[i] = x;
    x <<= 1;
    if (x & 0x100 != 0) x ^= 0x11D;
  }
  for (var i = 255; i < 512; i++) {
    t[i] = t[i - 255];
  }
  return t;
}

Uint8List _buildLog() {
  final t = Uint8List(256);
  for (var i = 0; i < 255; i++) {
    t[_exp[i]] = i;
  }
  return t;
}

int _mul(int a, int b) => a == 0 || b == 0 ? 0 : _exp[_log[a] + _log[b]];

/// Computes error correction codewords of one fixed length for many blocks;
/// the generator polynomial of each length is built once and cached.
class QrReedSolomon {
  /// Uses the generator of degree [ecLength]: the product of (x - a^i) for i
  /// in 0 until [ecLength].
  QrReedSolomon(int ecLength)
    : _gen = _generators.putIfAbsent(ecLength, () => _generator(ecLength));

  /// Generator polynomials by error correction length.
  static final Map<int, Uint8List> _generators = {};

  // Coefficients without the leading 1, highest degree first.
  final Uint8List _gen;

  static Uint8List _generator(int degree) {
    // poly[0] is the leading coefficient.
    var poly = Uint8List(1)..[0] = 1;
    for (var i = 0; i < degree; i++) {
      final next = Uint8List(poly.length + 1);
      final root = _exp[i];
      for (var j = 0; j < poly.length; j++) {
        next[j] ^= poly[j];
        next[j + 1] ^= _mul(poly[j], root);
      }
      poly = next;
    }
    return Uint8List.sublistView(poly, 1);
  }

  /// The error correction codewords for [data]: the remainder of
  /// data(x) * x^n divided by the generator.
  Uint8List remainder(List<int> data) {
    final n = _gen.length;
    final rem = Uint8List(n);
    for (final b in data) {
      final factor = b ^ rem[0];
      rem.setRange(0, n - 1, rem, 1);
      rem[n - 1] = 0;
      if (factor == 0) continue;
      for (var i = 0; i < n; i++) {
        rem[i] ^= _mul(_gen[i], factor);
      }
    }
    return rem;
  }
}
