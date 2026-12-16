import 'dart:convert';

import 'package:glyphprint/glyphprint.dart';
import 'package:glyphprint/src/qr/qr_code.dart'
    show qrAddErrorCorrection, qrEncodeWithMask, qrPenalty;
import 'package:glyphprint/src/qr/qr_tables.dart';
import 'package:test/test.dart';

/// Byte-mode capacity from the tables (4 mode bits + count bits); the
/// literal ISO numbers pinning it are in the 'byte capacities' test.
int capacity(int version, QrEcc ecc) {
  final countBits = version < 10 ? 8 : 16;
  return (qrDataCodewords(version, ecc) * 8 - 4 - countBits) ~/ 8;
}

/// Raw data modules of a symbol, from its geometry (independent of tables).
int rawModules(int v) {
  var r = (16 * v + 128) * v + 64;
  if (v >= 2) {
    final n = v ~/ 7 + 2;
    r -= (25 * n - 10) * n - 55;
    if (v >= 7) r -= 36;
  }
  return r;
}

/// Alignment centres computed by formula (cross-check for the table).
List<int> alignmentByFormula(int v) {
  if (v == 1) return [];
  final n = v ~/ 7 + 2;
  final step = v == 32 ? 26 : (v * 4 + n * 2 + 1) ~/ (n * 2 - 2) * 2;
  final out = <int>[6];
  for (var pos = v * 4 + 10; out.length < n; pos -= step) {
    out.insert(1, pos);
  }
  return out;
}

String ascii(int n) =>
    String.fromCharCodes(List.generate(n, (i) => 0x21 + (i * 7) % 94));

void main() {
  group('tables', () {
    test('blocks * ecPerBlock + data == total for every version/level', () {
      for (var v = 1; v <= 40; v++) {
        for (final ecc in QrEcc.values) {
          expect(
            qrBlockCount(v, ecc) * qrEcPerBlock(v, ecc) +
                qrDataCodewords(v, ecc),
            qrTotalCodewords(v),
            reason: 'v$v $ecc',
          );
          expect(qrDataCodewords(v, ecc), greaterThan(0));
        }
      }
    });

    test('total codewords and remainder bits match the geometry', () {
      for (var v = 1; v <= 40; v++) {
        expect(qrTotalCodewords(v), rawModules(v) ~/ 8, reason: 'v$v');
        expect(qrRemainderBits(v), rawModules(v) % 8, reason: 'v$v');
      }
    });

    test('alignment positions match the spacing rule', () {
      for (var v = 1; v <= 40; v++) {
        expect(qrAlignmentPositions(v), alignmentByFormula(v), reason: 'v$v');
      }
    });

    test('byte capacities are the literal ISO/IEC 18004 table 7 numbers', () {
      // Byte-mode capacity, pinned from the standard (not from any formula
      // used by the encoder): version -> [L, M, Q, H].
      const iso = {
        1: [17, 14, 11, 7],
        5: [106, 84, 60, 44],
        10: [271, 213, 151, 119],
        20: [858, 666, 482, 382],
        40: [2953, 2331, 1663, 1273],
      };
      iso.forEach((v, caps) {
        for (final ecc in QrEcc.values) {
          final cap = caps[ecc.index];
          expect(capacity(v, ecc), cap, reason: '$ecc v$v table');
          // The encoder agrees at the boundary: cap fits, cap + 1 does not.
          expect(
            QrCode.encode(ascii(cap), ecc: ecc, minVersion: v).version,
            v,
            reason: '$ecc v$v holds $cap',
          );
          if (v < 40) {
            expect(
              QrCode.encode(ascii(cap + 1), ecc: ecc, minVersion: v).version,
              greaterThan(v),
              reason: '$ecc v$v rejects ${cap + 1}',
            );
          }
        }
      });
    });

    test('a wrong data length is a StateError naming the table length', () {
      final ok = List<int>.filled(qrDataCodewords(5, QrEcc.medium), 0x55);
      expect(
        qrAddErrorCorrection(5, QrEcc.medium, ok).length,
        qrTotalCodewords(5),
      );
      for (final bad in [
        ok.sublist(1),
        [...ok, 0],
      ]) {
        expect(
          () => qrAddErrorCorrection(5, QrEcc.medium, bad),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('${ok.length}'),
            ),
          ),
        );
      }
    });
  });

  group('encode', () {
    test('https://example.com at medium is version 2, size 25', () {
      final q = QrCode.encode('https://example.com');
      expect(q.version, 2);
      expect(q.size, 25);
      expect(q.ecc, QrEcc.medium);
    });

    test('11 bytes at quartile is version 1, size 21', () {
      final q = QrCode.encode('HELLO WORLD', ecc: QrEcc.quartile);
      expect(q.version, 1);
      expect(q.size, 21);
    });

    test('minVersion raises the version', () {
      final q = QrCode.encode('a', minVersion: 7);
      expect(q.version, 7);
      expect(q.size, 45);
      expect(() => QrCode.encode('a', minVersion: 0), throwsArgumentError);
      expect(() => QrCode.encode('a', minVersion: 41), throwsArgumentError);
    });

    test('finder patterns at three corners', () {
      final q = QrCode.encode('finder', minVersion: 3);
      final n = q.size;
      for (final (ox, oy) in [(0, 0), (n - 7, 0), (0, n - 7)]) {
        for (var y = 0; y < 7; y++) {
          for (var x = 0; x < 7; x++) {
            final ring = x == 0 || y == 0 || x == 6 || y == 6;
            final core = x >= 2 && x <= 4 && y >= 2 && y <= 4;
            expect(
              q.module(ox + x, oy + y),
              ring || core,
              reason: 'finder at ($ox,$oy) module ($x,$y)',
            );
          }
        }
      }
      // Separators are light.
      for (var i = 0; i < 8; i++) {
        expect(q.module(7, i), isFalse);
        expect(q.module(i, 7), isFalse);
        expect(q.module(n - 8, i), isFalse);
        expect(q.module(i, n - 8), isFalse);
      }
      // The bottom-right corner has no finder.
      expect([
        for (var i = 0; i < 7; i++) q.module(n - 7 + i, n - 7),
      ], isNot(everyElement(isTrue)));
    });

    test('timing patterns on row and column 6', () {
      final q = QrCode.encode('timing', minVersion: 5);
      for (var i = 8; i < q.size - 8; i++) {
        expect(q.module(i, 6), i.isEven, reason: 'row 6 x=$i');
        expect(q.module(6, i), i.isEven, reason: 'col 6 y=$i');
      }
    });

    test('dark module at (8, 4*version+9)', () {
      for (final v in [1, 2, 7, 15, 40]) {
        final q = QrCode.encode('d', minVersion: v);
        expect(q.module(8, 4 * v + 9), isTrue, reason: 'v$v');
      }
    });

    test('exactly capacity fits; one more byte moves up or throws', () {
      for (final ecc in QrEcc.values) {
        for (var v = 1; v <= 40; v++) {
          final cap = capacity(v, ecc);
          expect(
            QrCode.encode(ascii(cap), ecc: ecc, minVersion: v).version,
            v,
            reason: '$ecc v$v at capacity',
          );
          if (v < 40) {
            expect(
              QrCode.encode(ascii(cap + 1), ecc: ecc, minVersion: v).version,
              v + 1,
              reason: '$ecc v$v capacity+1',
            );
          } else {
            expect(
              () => QrCode.encode(ascii(cap + 1), ecc: ecc),
              throwsArgumentError,
            );
          }
        }
      }
    });

    test('counts UTF-8 bytes, not characters', () {
      // 7 Cyrillic letters = 14 bytes: medium v1 holds exactly 14.
      expect(QrCode.encode('Приветы').version, 1);
      expect(utf8.encode('Приветик').length, 16);
      expect(QrCode.encode('Приветик').version, 2);
    });

    test('empty text throws', () {
      expect(() => QrCode.encode(''), throwsArgumentError);
    });

    test('over capacity throws with byte length and maximum', () {
      expect(
        () => QrCode.encode(ascii(1274), ecc: QrEcc.high),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message.toString(),
            'message',
            allOf(contains('1274'), contains('1273')),
          ),
        ),
      );
    });

    test('deterministic', () {
      String dump(QrCode q) =>
          q.toBitmap(moduleSize: 1, quietZone: 0).toDebugString();
      final a = QrCode.encode('same input, same symbol', ecc: QrEcc.high);
      final b = QrCode.encode('same input, same symbol', ecc: QrEcc.high);
      expect(dump(a), dump(b));
    });

    test('chosen mask has the lowest penalty, ties to lowest index', () {
      for (final text in ['a', 'https://example.com/path?x=1&y=2', ascii(90)]) {
        final chosen = QrCode.encode(text);
        final dump = chosen
            .toBitmap(moduleSize: 1, quietZone: 0)
            .toDebugString();
        final penalties = [
          for (var m = 0; m < 8; m++)
            qrPenalty(qrEncodeWithMask(text, QrEcc.medium, m)),
        ];
        final best = penalties.indexOf(
          penalties.reduce((a, b) => a < b ? a : b),
        );
        expect(
          qrEncodeWithMask(
            text,
            QrEcc.medium,
            best,
          ).toBitmap(moduleSize: 1, quietZone: 0).toDebugString(),
          dump,
        );
      }
    });
  });

  group('toBitmap', () {
    test('size and module scaling', () {
      final q = QrCode.encode('bitmap');
      final b = q.toBitmap(moduleSize: 3, quietZone: 2);
      expect(b.width, (q.size + 4) * 3);
      expect(b.height, (q.size + 4) * 3);
      for (var y = 0; y < q.size; y++) {
        for (var x = 0; x < q.size; x++) {
          for (final (dx, dy) in [(0, 0), (2, 2)]) {
            expect(b.pixel((x + 2) * 3 + dx, (y + 2) * 3 + dy), q.module(x, y));
          }
        }
      }
      // Quiet zone is light.
      for (var i = 0; i < b.width; i++) {
        expect(b.pixel(i, 0), isFalse);
        expect(b.pixel(0, i), isFalse);
      }
    });

    test('default is moduleSize 4, quietZone 4', () {
      final q = QrCode.encode('x');
      expect(q.toBitmap().width, (q.size + 8) * 4);
    });

    test('invalid arguments throw', () {
      final q = QrCode.encode('x');
      expect(() => q.toBitmap(moduleSize: 0), throwsArgumentError);
      expect(() => q.toBitmap(quietZone: -1), throwsArgumentError);
      expect(q.toBitmap(moduleSize: 1, quietZone: 0).width, q.size);
    });
  });
}
