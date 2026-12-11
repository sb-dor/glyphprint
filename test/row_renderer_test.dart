import 'package:glyphprint/glyphprint.dart';
import 'package:test/test.dart';

Bitmap render(List<PrintRow> rows, [PaperWidth p = PaperWidth.mm80]) =>
    RowRenderer(paper: p).render(rows);

/// Whether the glyph for [rune] at scale [s] sits at cell [col], x offset [dx].
bool matchesGlyph(
  Bitmap b,
  GlyphFont f,
  int rune,
  int col,
  int s, {
  int dx = 0,
  int dy = 0,
}) {
  final g = f.glyph(rune)!;
  for (var y = 0; y < f.cellHeight * s; y++) {
    for (var x = 0; x < f.cellWidth * s; x++) {
      final want = (g[y ~/ s] >> (f.cellWidth - 1 - x ~/ s)) & 1 == 1;
      if (b.pixel(dx + col * f.cellWidth * s + x, dy + y) != want) return false;
    }
  }
  return true;
}

bool blank(Bitmap b, int x0, int y0, int w, int h) {
  for (var y = y0; y < y0 + h; y++) {
    for (var x = x0; x < x0 + w; x++) {
      if (b.pixel(x, y)) return false;
    }
  }
  return true;
}

void main() {
  final reg = BitmapFont.regular;
  test('result is paper wide; scale 1 A at x 0', () {
    final b = render([const PrintRow('A')]);
    expect(b.width, 576);
    expect(b.height, 24);
    expect(matchesGlyph(b, reg, 0x41, 0, 1), isTrue);
  });
  test('scale 2 doubles', () {
    final b = render([const PrintRow('A', scale: 2)]);
    expect(b.height, 48);
    expect(matchesGlyph(b, reg, 0x41, 0, 2), isTrue);
  });
  test('wraps at 48 on mm80 and 32 on mm58', () {
    expect(render([PrintRow('x' * 49)]).height, 48);
    expect(render([PrintRow('x' * 48)]).height, 24);
    expect(render([PrintRow('x' * 33)], PaperWidth.mm58).height, 48);
    expect(render([PrintRow('x' * 32)], PaperWidth.mm58).height, 24);
  });
  test('wraps at scale 2 (capacity 24)', () {
    final b = render([PrintRow('x' * 25, scale: 2)]);
    expect(b.height, 96);
    expect(matchesGlyph(b, reg, 0x78, 0, 2, dy: 48), isTrue);
    expect(blank(b, 12 * 2, 48, 100, 48), isTrue);
  });
  test('centered A starts at (576-12)~/2', () {
    final b = render([const PrintRow('A', align: RowAlign.center)]);
    expect(matchesGlyph(b, reg, 0x41, 0, 1, dx: (576 - 12) ~/ 2), isTrue);
    expect(blank(b, 0, 0, 282, 24), isTrue);
  });
  test('bold row uses bold font', () {
    final b = render([const PrintRow('A', bold: true)]);
    expect(matchesGlyph(b, BitmapFont.bold, 0x41, 0, 1), isTrue);
  });
  test('missing runes draw the placeholder, one cell, never throw', () {
    final ph = render([const PrintRow('￿')]);
    expect(ph.toDebugString().contains('#'), isTrue);
    final emoji = render([const PrintRow('😀b')]);
    expect(emoji.rows(0, 24).toDebugString(), isNotEmpty);
    final first = render([const PrintRow('😀')]);
    expect(first.toDebugString(), ph.toDebugString());
    // surrogate pair is one cell: b sits in cell 1
    expect(matchesGlyph(emoji, reg, 0x62, 1, 1), isTrue);
    // box shape at 12x24: x 2..9, y 2..21
    expect(ph.pixel(2, 2), isTrue);
    expect(ph.pixel(9, 21), isTrue);
    expect(ph.pixel(5, 10), isFalse);
    expect(ph.pixel(1, 1), isFalse);
    expect(ph.pixel(10, 5), isFalse);
    // scaled and bold placeholder also work
    expect(render([const PrintRow('😀', scale: 2, bold: true)]).height, 48);
  });
  test('tab is a space; zero-width takes no cell', () {
    final zw = render([const PrintRow('a​b﻿')]);
    expect(matchesGlyph(zw, reg, 0x62, 1, 1), isTrue);
    expect(blank(zw, 24, 0, 100, 24), isTrue);
    final tab = render([const PrintRow('a\tb')]);
    expect(matchesGlyph(tab, reg, 0x62, 2, 1), isTrue);
    expect(blank(tab, 12, 0, 12, 24), isTrue);
  });
  test('no-break spaces U+00A0 and U+202F are one blank cell', () {
    for (final nbsp in ['\u00A0', '\u202F']) {
      final b = render([PrintRow('a${nbsp}b')]);
      expect(matchesGlyph(b, reg, 0x62, 2, 1), isTrue, reason: nbsp);
      expect(blank(b, 12, 0, 12, 24), isTrue, reason: nbsp);
    }
  });
  test('carriage return is dropped; CRLF is one line break', () {
    final crlf = render([const PrintRow('a\r\nb')]);
    expect(crlf.height, 48);
    expect(blank(crlf, 12, 0, 564, 24), isTrue);
    expect(matchesGlyph(crlf, reg, 0x62, 0, 1, dy: 24), isTrue);
    final cr = render([const PrintRow('a\rb')]);
    expect(cr.height, 24);
    expect(matchesGlyph(cr, reg, 0x62, 1, 1), isTrue);
  });
  test('newline starts a new row', () {
    final b = render([const PrintRow('a\nb')]);
    expect(b.height, 48);
    expect(matchesGlyph(b, reg, 0x62, 0, 1, dy: 24), isTrue);
  });
  test('spacer and empty', () {
    final s = render([const PrintRow.spacer(10)]);
    expect(s.height, 10);
    expect(s.width, 576);
    expect(blank(s, 0, 0, 576, 10), isTrue);
    expect(render([]).height, 0);
  });
  test('top rows of cell are kept (modifier letters)', () {
    final b = render([const PrintRow('ʻ')]);
    expect(matchesGlyph(b, reg, 0x2BB, 0, 1), isTrue);
  });
}
