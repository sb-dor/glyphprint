import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

Bitmap render(List<PrintRow> rows, [PaperWidth p = PaperWidth.mm80]) =>
    RowRenderer(paper: p).render(rows);

Bitmap pattern(int w, int h) {
  final b = Bitmap(w, h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if ((x + y).isEven) b.set(x, y);
    }
  }
  return b;
}

void main() {
  test('centered image lands at (dots - w) ~/ 2, height exact', () {
    final src = pattern(12, 4);
    final out = render([PrintRow.image(src)]);
    expect(out.width, 576);
    expect(out.height, 4);
    const x0 = (576 - 12) ~/ 2;
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 576; x++) {
        final want = x >= x0 && x < x0 + 12 && src.pixel(x - x0, y);
        expect(out.pixel(x, y), want, reason: '($x,$y)');
      }
    }
  });

  test('left aligned image starts at x = 0', () {
    final src = pattern(12, 4);
    final out = render([PrintRow.image(src, align: RowAlign.left)]);
    for (var y = 0; y < 4; y++) {
      for (var x = 0; x < 12; x++) {
        expect(out.pixel(x, y), src.pixel(x, y));
      }
      expect(out.pixel(300, y), isFalse);
    }
  });

  test('image on 58 mm centres on 384 dots', () {
    final out = render([PrintRow.image(pattern(10, 2))], PaperWidth.mm58);
    expect(out.width, 384);
    expect(out.pixel((384 - 10) ~/ 2, 0), isTrue);
  });

  test('image wider than the paper is scaled down, last column kept', () {
    final src = Bitmap(1000, 10);
    for (var y = 0; y < 10; y++) {
      src.set(999, y);
    }
    final out = render([PrintRow.image(src)]);
    expect(out.width, 576);
    expect(out.height, 6);
    expect(out.pixel(575, 2), isTrue);
  });

  test('zero-size images add no rows', () {
    expect(render([PrintRow.image(Bitmap(0, 5))]).height, 0);
    expect(render([PrintRow.image(Bitmap(5, 0))]).height, 0);
  });

  test('all-white image is blank but takes its height', () {
    final out = render([PrintRow.image(Bitmap(8, 3))]);
    expect(out.height, 3);
    expect(out.toPacked().every((b) => b == 0), isTrue);
  });

  test('image row exposes the bitmap, text rows do not', () {
    final b = Bitmap(2, 2);
    expect(PrintRow.image(b).image, same(b));
    expect(const PrintRow('x').image, isNull);
    expect(const PrintRow.spacer(3).image, isNull);
  });

  group('heightScale', () {
    test('2 wide, 3 tall, 72 dots high', () {
      final out = render([const PrintRow('A', scale: 2, heightScale: 3)]);
      expect(out.height, 72);
      final f = BitmapFont.regular;
      final g = f.glyph(0x41)!;
      for (var y = 0; y < f.cellHeight * 3; y++) {
        for (var x = 0; x < f.cellWidth * 2; x++) {
          final want = (g[y ~/ 3] >> (f.cellWidth - 1 - x ~/ 2)) & 1 == 1;
          expect(out.pixel(x, y), want, reason: '($x,$y)');
        }
      }
    });

    test('capacity stays cols ~/ scale', () {
      // 80 mm: 48 cols, scale 2 -> 24 per line; 25 chars -> 2 lines of 72.
      final out = render([PrintRow('A' * 25, scale: 2, heightScale: 3)]);
      expect(out.height, 2 * 24 * 3);
    });

    test('values below 1 count as 1', () {
      expect(render([const PrintRow('A', heightScale: 0)]).height, 24);
      expect(
        render([const PrintRow('A', scale: 2, heightScale: -4)]).height,
        24,
      );
    });

    test('null heightScale follows scale', () {
      expect(render([const PrintRow('A', scale: 2)]).height, 48);
    });

    test('height-only scale keeps width 1', () {
      final out = render([const PrintRow('A', heightScale: 2)]);
      expect(out.height, 48);
      final f = BitmapFont.regular;
      final g = f.glyph(0x41)!;
      for (var y = 0; y < 48; y++) {
        for (var x = 0; x < f.cellWidth; x++) {
          expect(
            out.pixel(x, y),
            (g[y ~/ 2] >> (f.cellWidth - 1 - x)) & 1 == 1,
          );
        }
      }
    });
  });
}
