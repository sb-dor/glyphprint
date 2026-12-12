import 'dart:typed_data';

import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

Uint8List rgba(int w, int h, List<int> px) => Uint8List.fromList(px);

void main() {
  group('fromRgba', () {
    test('opaque black is all ink', () {
      final b = Bitmap.fromRgba(
        2,
        2,
        rgba(2, 2, List.generate(16, (i) => i % 4 == 3 ? 255 : 0)),
      );
      expect(b.toDebugString(), '##\n##');
    });

    test('opaque white is no ink', () {
      final b = Bitmap.fromRgba(2, 2, Uint8List(16)..fillRange(0, 16, 255));
      expect(b.toDebugString(), '..\n..');
    });

    test('fully transparent counts as white', () {
      final b = Bitmap.fromRgba(2, 2, Uint8List(16));
      expect(b.toDebugString(), '..\n..');
    });

    test('alpha 128 black composites over white to ink', () {
      final b = Bitmap.fromRgba(
        1,
        1,
        rgba(1, 1, [0, 0, 0, 128]),
        dither: false,
        threshold: 128,
      );
      expect(b.pixel(0, 0), isTrue);
    });

    test('wrong buffer length and bad sizes throw', () {
      expect(() => Bitmap.fromRgba(2, 2, Uint8List(15)), throwsArgumentError);
      expect(() => Bitmap.fromRgba(-1, 2, Uint8List(0)), throwsArgumentError);
      expect(
        () => Bitmap.fromRgba(1, 1, Uint8List(4), maxWidth: 0),
        throwsArgumentError,
      );
    });

    test('maxWidth downscales before thresholding', () {
      // 4x4 checker of 2x2 blocks: black, white / white, black.
      final px = <int>[];
      for (var y = 0; y < 4; y++) {
        for (var x = 0; x < 4; x++) {
          final black = (x ~/ 2 + y ~/ 2).isEven;
          final v = black ? 0 : 255;
          px.addAll([v, v, v, 255]);
        }
      }
      final b = Bitmap.fromRgba(4, 4, Uint8List.fromList(px), maxWidth: 2);
      expect(b.toDebugString(), '#.\n.#');
    });
  });

  group('fromLuma', () {
    test('ramp undithered thresholds at 128', () {
      final b = Bitmap.fromLuma(
        4,
        1,
        Uint8List.fromList([0, 85, 170, 255]),
        dither: false,
      );
      expect(b.toDebugString(), '##..');
    });

    test('mid gray dithers to about half ink', () {
      final b = Bitmap.fromLuma(64, 1, Uint8List(64)..fillRange(0, 64, 128));
      var ink = 0;
      for (var x = 0; x < 64; x++) {
        if (b.pixel(x, 0)) ink++;
      }
      expect(ink, inInclusiveRange(25, 38)); // 40-60% of 64
    });

    test('Floyd-Steinberg pushes error to the right neighbour', () {
      // 100 is ink (error 100); next pixel becomes 100 + 100*7/16 = 143.75,
      // which is white.
      final b = Bitmap.fromLuma(2, 1, Uint8List.fromList([100, 100]));
      expect(b.toDebugString(), '#.');
    });

    test('Floyd-Steinberg pushes error down', () {
      // First pixel 100 is ink (error 100); the one below gets
      // 100 + 100*5/16 = 131.25, which is white.
      final b = Bitmap.fromLuma(1, 2, Uint8List.fromList([100, 100]));
      expect(b.toDebugString(), '#\n.');
    });

    test('zero size gives an empty bitmap', () {
      final b = Bitmap.fromLuma(0, 5, Uint8List(0));
      expect(b.width, 0);
      expect(b.height, 5);
      final c = Bitmap.fromLuma(5, 0, Uint8List(0), maxWidth: 2);
      expect(c.height, 0);
    });

    test('non-integer downscale keeps a lone ink column', () {
      // 1000x10, last column black. Target width 576: last target column
      // covers 1/1.736 = 58% ink, so it stays ink; no column is dropped.
      final px = Uint8List(10000)..fillRange(0, 10000, 255);
      for (var y = 0; y < 10; y++) {
        px[y * 1000 + 999] = 0;
      }
      final b = Bitmap.fromLuma(1000, 10, px, maxWidth: 576, dither: false);
      expect(b.width, 576);
      expect(b.height, 6); // round(10 * 0.576)
      for (var y = 0; y < b.height; y++) {
        expect(b.pixel(575, y), isTrue, reason: 'row $y');
      }
      expect(b.pixel(0, 0), isFalse);
    });

    test('maxWidth keeps height at least 1 row', () {
      final b = Bitmap.fromLuma(100, 1, Uint8List(100), maxWidth: 10);
      expect(b.width, 10);
      expect(b.height, 1);
    });
  });

  group('scaledToWidth', () {
    Bitmap fromText(String s) {
      final rows = s.split('\n');
      final b = Bitmap(rows.first.length, rows.length);
      for (var y = 0; y < rows.length; y++) {
        for (var x = 0; x < rows[y].length; x++) {
          if (rows[y][x] == '#') b.set(x, y);
        }
      }
      return b;
    }

    test('wider or equal width returns an equal copy', () {
      final b = fromText('#.#\n.#.');
      final c = b.scaledToWidth(10);
      expect(c.toDebugString(), b.toDebugString());
      expect(identical(c, b), isFalse);
      expect(b.scaledToWidth(3).toDebugString(), b.toDebugString());
    });

    test('below 1 throws', () {
      expect(() => Bitmap(4, 4).scaledToWidth(0), throwsArgumentError);
    });

    test('integer ratio is 50 percent area vote', () {
      expect(fromText('##..').scaledToWidth(2).toDebugString(), '#.');
      expect(fromText('#...').scaledToWidth(2).toDebugString(), '#.');
      expect(fromText('.#..').scaledToWidth(2).toDebugString(), '#.');
      expect(fromText('....').scaledToWidth(2).toDebugString(), '..');
    });

    test('3 to 2 never drops a column', () {
      expect(fromText('#.#').scaledToWidth(2).toDebugString(), '##');
    });

    test('last column of a wide bitmap survives', () {
      final b = Bitmap(1000, 10);
      for (var y = 0; y < 10; y++) {
        b.set(999, y);
      }
      final c = b.scaledToWidth(576);
      expect(c.width, 576);
      expect(c.height, 6);
      expect(c.pixel(575, 3), isTrue);
    });

    test('height is at least one row', () {
      expect(Bitmap(100, 1).scaledToWidth(10).height, 1);
    });
  });
}
